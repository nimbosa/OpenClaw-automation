# Runbook

## Daily operations

- **Start the head**: run `openclaw start` (or `brew services start openclaw`) to launch the gateway.
- **Check status**: `openclaw status` displays the health of the gateway and agents.
- **Monitor metrics**: scrape `deployments/macbook-pro-head/metrics/metrics.prom` with Prometheus or view manually.
- **Run a health audit**: execute `deployments/macbook-pro-head/health_audit.sh` to call `openclaw doctor` and wrapper checks in one go.
- **Review alerts**: INFO/WARN/ALERT/CRIT levels guide urgency.

## Recovery and escalation

- **Minor issues**: consult the troubleshooting section and run appropriate wrappers (e.g. rotate logs, restart agents).
- **Take a snapshot**: use `deployments/macbook-pro-head/dr/lab_snapshot_create.sh` to capture current state before attempting fixes.
- **Disaster recovery**: when the head is unrecoverable, run `deployments/macbook-pro-head/dr/lab_dr_bootstrap.sh` on a clean machine to restore from the latest snapshot.
- **Escalate**: if automation cannot recover, hand over to the engineering team.

## Rollout and operations

- **Signed wrappers**: all operations go through the wrapper scripts in `deployments/macbook-pro-head/wrappers/`.
- **macOS nodes**: execute scripts under `deployments/macos-nodes/wrappers/remote_actions/` via SSH from the head.
- **Windows nodes**: use `deployments/windows11-wsl/wrappers/lab_exec_windows.ps1` for remote commands.
- **GitOps deployment**: push changes to the `main` branch; a CI job validates and applies updates to the head via the signed wrapper. See `docs/GITOPS.md` for details.