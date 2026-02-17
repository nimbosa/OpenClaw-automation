#!/bin/bash
# Perform a basic backup on a macOS node.

set -e

BACKUP_DIR="${1:-/tmp/lab-backup}"
SOURCE_DIR="${2:-/etc}"

mkdir -p "${BACKUP_DIR}"

TIMESTAMP=$(date +"%Y%m%d%H%M%S")
ARCHIVE="${BACKUP_DIR}/backup-${TIMESTAMP}.tar.gz"

echo "Backing up ${SOURCE_DIR} to ${ARCHIVE}..."
tar -czf "${ARCHIVE}" "${SOURCE_DIR}"

echo "Backup complete."