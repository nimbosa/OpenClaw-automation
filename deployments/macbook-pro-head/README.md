# MacBook Pro head

This folder contains everything needed to run the head gateway.

Purpose:
- Acts as the brain of the lab.
- Runs the OpenClaw gateway and manages agents.
- Owns the WhatsApp control channel.
- Stores signing keys, metrics, and disaster‑recovery tooling.

Key files:
- `setup/install.sh`: one‑shot installer for this MacBook Pro.
- `openclaw/openclaw.json`: defines the gateway, agents, and WhatsApp allowlist.
- `wrappers/`: signed execution layer.
- `dr/`: disaster‑recovery bootstrap and snapshot tooling.
- `metrics/metrics.prom`: Prometheus metrics exported by the head.