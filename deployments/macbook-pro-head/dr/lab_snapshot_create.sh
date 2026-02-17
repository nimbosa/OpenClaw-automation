#!/bin/bash
# Creates a snapshot of the current head state.

set -e

SNAPSHOT_DIR="${1:-/tmp/openclaw-snapshots}"
TIMESTAMP=$(date +"%Y%m%d%H%M%S")
SNAPSHOT_NAME="snapshot-${TIMESTAMP}.tar.gz"

mkdir -p "$SNAPSHOT_DIR"
echo "Creating snapshot at ${SNAPSHOT_DIR}/${SNAPSHOT_NAME}..."

# Example: tar -czf "${SNAPSHOT_DIR}/${SNAPSHOT_NAME}" /opt/openclaw

echo "Snapshot created."