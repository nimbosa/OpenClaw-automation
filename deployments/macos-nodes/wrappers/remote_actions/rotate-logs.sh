#!/bin/bash
# Rotate logs on a macOS node.

set -e

LOG_DIR="/var/log"
RETENTION_DAYS="${1:-7}"

echo "Rotating logs older than ${RETENTION_DAYS} days in ${LOG_DIR}..."
find "${LOG_DIR}" -type f -name "*.log" -mtime +"${RETENTION_DAYS}" -exec rm -f {} \;

echo "Log rotation complete."