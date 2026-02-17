# GitOps flow

All configuration and scripts live in this repository. Automate deployment by watching the main branch:

- A CI pipeline validates changes (lint scripts, run self‑tests).
- On merge, push configuration to the head gateway via a signed wrapper.
- The head gateway applies changes to the lab nodes using `rsync` or similar.
- Disaster recovery snapshots are created after successful deployments.