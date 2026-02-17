#!/bin/bash
# Disaster‑recovery bootstrap script.

set -e

echo "Starting disaster recovery bootstrap..."

# Example: restore configs and restart services.

echo "Restoring configuration from snapshot..."
# tar -xzf /backups/latest-snapshot.tar.gz -C /

echo "Restarting head services..."
# systemctl restart openclaw

echo "Disaster recovery complete."