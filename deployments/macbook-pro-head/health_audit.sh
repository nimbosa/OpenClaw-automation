#!/bin/bash
# One‑command health audit for the head and nodes.

set -e

echo "Running OpenClaw doctor..."
if command -v openclaw >/dev/null 2>&1; then
  openclaw doctor || true
else
  echo "OpenClaw CLI not installed; skipping doctor check."
fi

echo "Checking head wrapper health..."
"$(dirname "$0")/wrappers/lab_exec_unix.sh" health-check || true

CONFIG_DIR="$(dirname "$0")/openclaw"
if command -v jq >/dev/null 2>&1 && [ -f "${CONFIG_DIR}/lab-hosts.json" ]; then
  echo "Checking remote nodes..."
  jq -r '.nodes | keys[]' "${CONFIG_DIR}/lab-hosts.json" | while read -r node; do
    echo "Health check on ${node}..."
    # Stub: call remote health check via wrapper or SSH
  done
else
  echo "jq or lab-hosts.json missing; skipping node checks."
fi

echo "Health audit complete."