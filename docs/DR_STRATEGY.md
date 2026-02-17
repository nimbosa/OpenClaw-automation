# Disaster recovery strategy

This document outlines how to restore the lab when the head gateway fails.

- Keep off‑site backups of `openclaw/` configuration and metrics.
- Use `lab_snapshot_create.sh` to generate snapshots regularly.
- In a disaster, run `lab_dr_bootstrap.sh` from a clean machine to restore state.
- Verify the restored environment using the self‑tests in `verification/`.