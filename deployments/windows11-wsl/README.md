# Windows 11 WSL

This folder contains scripts to prepare Windows 11 nodes with WSL and Docker.

Purpose:
- Fast, repeatable deployment of lab hosts.
- Suitable for fleet rollout across many machines.
- No gateway, no WhatsApp, no secrets stored.

Structure:
- `wsl/`: scripts to install and harden WSL.
- `docker/`: Docker configuration for the lab environment.
- `wrappers/`: PowerShell wrapper for executing lab commands.
- `verification/`: self‑test script for Windows nodes.