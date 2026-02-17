#!/bin/bash
# Self‑test script for a macOS node.

set -e

echo "Running node self‑test..."

# Check connectivity to head gateway; adjust address as needed.
HEAD_ADDR="${1:-192.168.1.1}"
ping -c 3 "${HEAD_ADDR}"

# Verify that backup script exists.
if [[ -x "$(dirname "$0")/../wrappers/remote_actions/backup.sh" ]]; then
  echo "Backup script present."
else
  echo "Backup script missing."
  exit 1
fi

echo "Node self‑test passed."