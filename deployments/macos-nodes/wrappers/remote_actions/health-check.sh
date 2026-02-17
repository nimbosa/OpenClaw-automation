#!/bin/bash
# Basic health check for a macOS node.

set -e

echo "Disk usage:"
df -h /

echo "CPU load:"
uptime

echo "Health check complete."