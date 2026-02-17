# macOS nodes

This folder defines scripts for additional macOS devices in the lab.

Purpose:
- These machines act as hands, not brains.
- No OpenClaw gateway or WhatsApp control lives here.
- They accept SSH from the head and run only local scripts.

Structure:
- `ssh/`: user creation and SSH hardening.
- `wrappers/remote_actions/`: scripts executed remotely by the head.
- `verification/`: self‑test scripts.