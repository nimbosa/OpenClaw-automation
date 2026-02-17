"""
Hybrid Orchestrator with Qwen3-30B Fallback & Critic (February 2026)

This module defines a production-ready orchestration framework that
automatically routes queries between cloud models (Claude Sonnet 4.5,
Grok 4.1) and local Ollama models (Qwen3 variants) based on budget
constraints and network availability. A critic/refiner pass using a
local 30B model ensures high-quality outputs when multiple subtasks
are executed.

Key features:

* **Cost and budget enforcement** – A Redis-backed `CostGuard`
  class tracks the number of cloud calls and total spend per day,
  enforcing configurable limits (default: $5 per day and 5 calls per
  day).
* **Connectivity checks** – Before calling cloud endpoints, the
  orchestrator verifies that the Perplexity API is reachable to avoid
  unnecessary failures.
* **Automatic fallback** – If budget limits are exceeded or the
  network is offline, the system falls back to a local Qwen3-30B
  model for both orchestration and real-time research.
* **Local batch execution** – Subtasks decomposed by the
  orchestrator are executed in parallel on local agents (8B/14B
  variants) and optionally reviewed by a 30B critic model.
* **FastAPI API** – Exposes `/orchestrate` and `/status` endpoints
  for integration with external applications such as OpenClaw.

For usage examples and configuration details, refer to the README or
integration documentation.
"""

import os
import asyncio
import json
from datetime import datetime
from typing import Dict, List, Optional

import redis
import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from loguru import logger

from crewai import Agent, Task, Crew, LLM
from perplexity import Perplexity


# ----------------------------------------------------------------------------
# Load environment variables
# ----------------------------------------------------------------------------
load_dotenv()


# ----------------------------------------------------------------------------
# Redis client for cost and fallback tracking
# ----------------------------------------------------------------------------
redis_client = redis.Redis(
    host=os.getenv("REDIS_HOST", "localhost"),
    port=int(os.getenv("REDIS_PORT", 6379)),
    decode_responses=True,
)


# ----------------------------------------------------------------------------
# Local model configuration
#
# The `LOCAL_OLLAMA` dictionary defines the available local models for
# standard tasks, coding tasks, and fallback/critic tasks. Adjust
# base URLs, temperatures, and maximum token limits as needed for your
# environment.
# ----------------------------------------------------------------------------
LOCAL_OLLAMA = {
    "mac_standard": {
        "model": "qwen3:8b-instruct",
        "base_url": "http://192.168.1.101:11434",
        "temperature": 0.5,
        "max_tokens": 2_048,
    },
    "windows_coding": {
        "model": "qwen3-coder:14b",
        "base_url": "http://192.168.1.100:11434",
        "temperature": 0.4,
        "max_tokens": 4_096,
    },
    "windows_critic": {
        # 30B MoE model quantized to fit an RTX 3080 10GB card
        "model": "qwen3:30b-a3b-instruct-q4_K_M",
        "base_url": "http://192.168.1.100:11434",
        "temperature": 0.6,
        "max_tokens": 8_192,
    },
}


# ----------------------------------------------------------------------------
# CostGuard class
#
# Tracks the number of cloud API calls and total spend. Enforces
# configured limits and records fallback usage.
# ----------------------------------------------------------------------------
class CostGuard:
    def __init__(self) -> None:
        self.max_calls_day: int = int(os.getenv("MAX_PERPLEXITY_CALLS_DAY", 5))
        self.max_spend_day: float = float(os.getenv("MAX_DAILY_SPEND", 5.0))
        date_key = datetime.now().strftime("%Y-%m-%d")
        self.daily_calls_key = f"perplexity_calls:{date_key}"
        self.daily_spend_key = f"perplexity_spend:{date_key}"
        self.fallback_key = f"fallback_count:{date_key}"

    def get_daily_calls(self) -> int:
        return int(redis_client.get(self.daily_calls_key) or 0)

    def get_daily_spend(self) -> float:
        return float(redis_client.get(self.daily_spend_key) or 0.0)

    def get_fallback_count(self) -> int:
        return int(redis_client.get(self.fallback_key) or 0)

    def can_call_cloud(self) -> tuple[bool, str]:
        calls = self.get_daily_calls()
        spend = self.get_daily_spend()
        if calls >= self.max_calls_day:
            return False, f"Daily call limit reached: {calls}/{self.max_calls_day}"
        if spend >= self.max_spend_day:
            return False, f"Daily spend limit reached: ${spend:.2f}/${self.max_spend_day}"
        return True, "OK"

    def track_call(self, cost: float) -> None:
        redis_client.incr(self.daily_calls_key)
        redis_client.expire(self.daily_calls_key, 86_400)
        redis_client.incrbyfloat(self.daily_spend_key, cost)
        redis_client.expire(self.daily_spend_key, 86_400)

    def track_fallback(self, reason: str) -> None:
        redis_client.incr(self.fallback_key)
        redis_client.expire(self.fallback_key, 86_400)
        logger.warning(f"Fallback triggered: {reason}. Count today: {self.get_fallback_count()}")


# Instantiate global CostGuard
cost_guard = CostGuard()


# ----------------------------------------------------------------------------
# Connectivity checker
# ----------------------------------------------------------------------------
async def check_internet_connectivity() -> bool:
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            resp = await client.get("https://api.perplexity.ai/")
            return resp.status_code in (200, 401, 403)
    except Exception:
        return False


# ----------------------------------------------------------------------------
# Perplexity client with automatic fallback to local 30B model
# ----------------------------------------------------------------------------
class PerplexityWithFallback:
    def __init__(self) -> None:
        self.client = Perplexity(api_key=os.getenv("PERPLEXITY_API_KEY"))
        critic_cfg = LOCAL_OLLAMA["windows_critic"]
        self.fallback_llm = LLM(
            model=f"ollama/{critic_cfg['model']}",
            base_url=critic_cfg['base_url'],
            temperature=critic_cfg['temperature'],
            max_tokens=critic_cfg['max_tokens'],
        )

    async def orchestrate(self, query: str) -> Dict:
        can_call, reason = cost_guard.can_call_cloud()
        if not can_call:
            cost_guard.track_fallback(reason)
            return await self._fallback_orchestrate(query, reason)
        online = await check_internet_connectivity()
        if not online:
            cost_guard.track_fallback("Internet unreachable")
            return await self._fallback_orchestrate(query, "Internet unreachable")

        prompt = (
            "Decompose this query into 3-5 executable subtasks for local Qwen3 agents.\n"
            "Output JSON: {\"subtasks\": [{\"type\": \"coding|review|standard\", \"desc\": \"...\"}]}.\n"
            f"Query: {query}\n"
            "Keep concise (<100 words per subtask)."
        )
        try:
            response = await asyncio.to_thread(
                self.client.chat.completions.create,
                model="anthropic/claude-sonnet-4.5-thinking",
                messages=[{"role": "user", "content": prompt}],
                max_tokens=500,
            )
            cost_guard.track_call(cost=0.05)
            content = response.choices[0].message.content
            try:
                parsed = json.loads(content)
                subtasks = parsed.get("subtasks", [{"type": "standard", "desc": query}])
            except json.JSONDecodeError:
                import re
                match = re.search(r"\{.*\"subtasks\".*\}", content, re.DOTALL)
                if match:
                    subtasks = json.loads(match.group()).get("subtasks", [])
                else:
                    subtasks = [{"type": "standard", "desc": query}]
            return {
                "subtasks": subtasks,
                "source": "claude-sonnet-4.5",
                "fallback": False,
            }
        except Exception as e:
            cost_guard.track_fallback(f"API error: {str(e)[:50]}")
            return await self._fallback_orchestrate(query, f"API error: {str(e)[:50]}")

    async def _fallback_orchestrate(self, query: str, reason: str) -> Dict:
        prompt = (
            "You are a task orchestrator. Decompose this query into 3-5 executable subtasks.\n"
            "Output JSON format: {\"subtasks\": [{\"type\": \"coding|review|standard\", \"desc\": \"brief description\"}]}\n"
            f"Query: {query}\n"
            "Be concise and actionable."
        )
        response = await asyncio.to_thread(self.fallback_llm.call, prompt)
        try:
            parsed = json.loads(response)
            subtasks = parsed.get("subtasks", [])
        except Exception:
            subtasks = [{"type": "standard", "desc": query}]
        return {
            "subtasks": subtasks,
            "source": "qwen3-30b-local-fallback",
            "fallback": True,
            "fallback_reason": reason,
        }

    async def research_realtime(self, query: str) -> str:
        can_call, reason = cost_guard.can_call_cloud()
        if not can_call:
            cost_guard.track_fallback(reason)
            return await self._fallback_research(query, reason)
        online = await check_internet_connectivity()
        if not online:
            cost_guard.track_fallback("Internet unreachable")
            return await self._fallback_research(query, "Internet unreachable")
        prompt = (
            "Real-time finance/events query. Cite recent sources. Concise (<1000 words).\n\n"
            f"Query: {query}"
        )
        try:
            response = await asyncio.to_thread(
                self.client.chat.completions.create,
                model="xai/grok-4.1-thinking",
                messages=[{"role": "user", "content": prompt}],
                max_tokens=1_500,
            )
            cost_guard.track_call(cost=0.03)
            return response.choices[0].message.content
        except Exception as e:
            cost_guard.track_fallback(f"API error: {str(e)[:50]}")
            return await self._fallback_research(query, f"API error: {str(e)[:50]}")

    async def _fallback_research(self, query: str, reason: str) -> str:
        prompt = (
            "**DISCLAIMER**: Operating offline. Cannot access real-time data. Providing analysis based on training data only.\n\n"
            f"Query: {query}\n\n"
            "Provide best-effort analysis with this limitation clearly stated."
        )
        result = await asyncio.to_thread(self.fallback_llm.call, prompt)
        return (
            f"[OFFLINE FALLBACK - No Real-Time Data]\n\n{result}\n\n---\n"
            f"Fallback Reason: {reason}"
        )


# Instantiate global PerplexityWithFallback
perplexity_fallback = PerplexityWithFallback()


# ----------------------------------------------------------------------------
# Local agent factory functions
#
# These helpers create agents with appropriate models and roles for coding,
# standard tasks, and critic passes.
# ----------------------------------------------------------------------------
def create_local_agent(task_type: str, role: Optional[str] = None) -> Agent:
    if role is None:
        role = f"{task_type.capitalize()} Specialist"
    if "coding" in task_type.lower():
        cfg = LOCAL_OLLAMA["windows_coding"]
    else:
        cfg = LOCAL_OLLAMA["mac_standard"]
    return Agent(
        role=role,
        goal=f"Execute {task_type} tasks efficiently",
        backstory=f"Expert in {task_type} with deep technical knowledge.",
        llm=LLM(
            model=f"ollama/{cfg['model']}",
            base_url=cfg['base_url'],
            temperature=cfg['temperature'],
            max_tokens=cfg['max_tokens'],
        ),
        verbose=False,
    )


def create_critic_agent() -> Agent:
    cfg = LOCAL_OLLAMA["windows_critic"]
    return Agent(
        role="Quality Critic & Refiner",
        goal="Review and refine outputs for accuracy, completeness, and quality",
        backstory=(
            "You are a senior quality assurance expert. Your role is to:\n"
            "1. Identify errors, inconsistencies, or gaps in reasoning\n"
            "2. Suggest specific improvements\n"
            "3. Validate technical accuracy\n"
            "4. Ensure completeness of deliverables\n\n"
            "You have high standards and provide actionable feedback."
        ),
        llm=LLM(
            model=f"ollama/{cfg['model']}",
            base_url=cfg['base_url'],
            temperature=cfg['temperature'],
            max_tokens=cfg['max_tokens'],
        ),
        verbose=False,
    )


# ----------------------------------------------------------------------------
# Batch execution with optional critic pass
# ----------------------------------------------------------------------------
async def execute_local_batch_with_critic(subtasks: List[Dict], enable_critic: bool = True) -> Dict:
    # Execute subtasks in parallel
    agents = []
    tasks = []
    for sub in subtasks:
        agent = create_local_agent(sub['type'])
        task = Task(
            description=sub['desc'],
            expected_output="Concise, actionable result",
            agent=agent,
        )
        agents.append(agent)
        tasks.append(task)
    crew = Crew(agents=agents, tasks=tasks, verbose=False)
    batch_results = await crew.kickoff_async()
    result_dict = {f"task_{i}": r for i, r in enumerate(batch_results)}
    # Critic pass
    if enable_critic and len(subtasks) > 1:
        critic = create_critic_agent()
        critic_task = Task(
            description=(
                "Review these results for quality, accuracy, and completeness:\n\n"
                f"{batch_results}\n\n"
                "Provide:\n"
                "1. Overall quality score (1-10)\n"
                "2. Specific issues found (if any)\n"
                "3. Recommended improvements\n"
                "4. Final verdict: APPROVE or NEEDS_REVISION"
            ),
            expected_output="Quality review report",
            agent=critic,
        )
        critic_crew = Crew(agents=[critic], tasks=[critic_task], verbose=False)
        critic_result = await critic_crew.kickoff_async()
        result_dict["critic_review"] = str(critic_result)
        result_dict["critic_enabled"] = True
    else:
        result_dict["critic_enabled"] = False
    return result_dict


# ----------------------------------------------------------------------------
# FastAPI endpoints
# ----------------------------------------------------------------------------
app = FastAPI(
    title="Hybrid Orchestrator with Fallback",
    description="Routes queries between cloud and local models with a critic pass.",
    version="2.0.0",
)


class QueryRequest(BaseModel):
    description: str
    is_finance_realtime: bool = False
    enable_critic: bool = True


class OrchestrateResponse(BaseModel):
    final: str
    plan: Dict
    local_results: Dict
    source: str
    fallback_used: bool
    critic_review: Optional[str] = None
    calls_today: int
    fallbacks_today: int
    spend_today: float
    budget_remaining: float


@app.post("/orchestrate", response_model=OrchestrateResponse)
async def orchestrate_endpoint(query: QueryRequest) -> OrchestrateResponse:
    start = datetime.now()
    # Finance/real-time research path
    if query.is_finance_realtime:
        result = await perplexity_fallback.research_realtime(query.description)
        return OrchestrateResponse(
            final=result,
            plan={"type": "direct_research"},
            local_results={},
            source="grok-4.1" if "[OFFLINE FALLBACK" not in result else "qwen3-30b-fallback",
            fallback_used="[OFFLINE FALLBACK" in result,
            critic_review=None,
            calls_today=cost_guard.get_daily_calls(),
            fallbacks_today=cost_guard.get_fallback_count(),
            spend_today=cost_guard.get_daily_spend(),
            budget_remaining=cost_guard.max_spend_day - cost_guard.get_daily_spend(),
        )
    # Standard orchestration path
    plan = await perplexity_fallback.orchestrate(query.description)
    local_results = await execute_local_batch_with_critic(
        plan["subtasks"], enable_critic=query.enable_critic
    )
    # Synthesis using mac standard model
    synth_agent = create_local_agent("standard", role="Synthesis Specialist")
    synth_task = Task(
        description=(
            "Synthesize these results into a cohesive final answer:\n\n"
            f"Subtask Results: {local_results}\n\n"
            f"Critic Review: {local_results.get('critic_review', '') if local_results.get('critic_enabled') else ''}\n"
        ),
        expected_output="Final synthesized answer",
        agent=synth_agent,
    )
    synth_crew = Crew(agents=[synth_agent], tasks=[synth_task], verbose=False)
    final_output = await synth_crew.kickoff_async()
    duration = (datetime.now() - start).total_seconds()
    logger.info(f"Workflow completed in {duration:.2f}s")
    return OrchestrateResponse(
        final=str(final_output),
        plan=plan,
        local_results=local_results,
        source=plan["source"],
        fallback_used=plan.get("fallback", False),
        critic_review=local_results.get("critic_review"),
        calls_today=cost_guard.get_daily_calls(),
        fallbacks_today=cost_guard.get_fallback_count(),
        spend_today=cost_guard.get_daily_spend(),
        budget_remaining=cost_guard.max_spend_day - cost_guard.get_daily_spend(),
    )


@app.get("/status")
async def status_endpoint() -> Dict:
    online = await check_internet_connectivity()
    can_call, reason = cost_guard.can_call_cloud()
    return {
        "date": datetime.now().strftime("%Y-%m-%d"),
        "internet_reachable": online,
        "cloud_available": can_call,
        "cloud_unavailable_reason": None if can_call else reason,
        "calls_today": cost_guard.get_daily_calls(),
        "max_calls_day": cost_guard.max_calls_day,
        "spend_today": cost_guard.get_daily_spend(),
        "max_spend_day": cost_guard.max_spend_day,
        "budget_remaining": cost_guard.max_spend_day - cost_guard.get_daily_spend(),
        "fallbacks_today": cost_guard.get_fallback_count(),
        "models": {
            "mac": LOCAL_OLLAMA["mac_standard"]["model"],
            "windows_coding": LOCAL_OLLAMA["windows_coding"]["model"],
            "windows_critic": LOCAL_OLLAMA["windows_critic"]["model"],
        },
    }


@app.get("/health")
async def health_check() -> Dict:
    try:
        redis_client.ping()
        return {"status": "healthy", "redis": "connected"}
    except redis.exceptions.ConnectionError:
        return {"status": "degraded", "redis": "disconnected"}


# ----------------------------------------------------------------------------
# Main entry point (for development/testing)
# ----------------------------------------------------------------------------
if __name__ == "__main__":
    import uvicorn
    logger.info("Starting Hybrid Orchestrator with Fallback...")
    logger.info(f"Daily budget: ${cost_guard.max_spend_day}")
    uvicorn.run(app, host="0.0.0.0", port=8000)