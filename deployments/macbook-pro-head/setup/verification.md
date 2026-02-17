# Verification

After installation, verify the head is working:

1. Run `./wrappers/lab_exec_unix.sh health-check` and ensure it prints a status.
2. Check that `metrics/metrics.prom` is being updated.
3. Trigger a snapshot with `./dr/lab_snapshot_create.sh` and confirm the archive exists.