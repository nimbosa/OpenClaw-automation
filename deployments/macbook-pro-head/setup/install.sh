#!/bin/bash
# One‑shot installer for the MacBook Pro head.

set -euo pipefail

echo "Installing OpenClaw head on macOS..."

# Ensure Homebrew is available.
if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew not found; installing..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# Install required packages.
brew install jq rsync

# Set installation directory.
INSTALL_DIR="${OPENCLAW_DIR:-/usr/local/openclaw}"
echo "Using installation directory: ${INSTALL_DIR}"

# Copy files to installation directory.
sudo mkdir -p "${INSTALL_DIR}"
sudo rsync -a --exclude 'deployments/macbook-pro-head/setup' "$(pwd)/" "${INSTALL_DIR}/"

echo "Generating initial configuration..."
cp "${INSTALL_DIR}/deployments/macbook-pro-head/openclaw/openclaw.json" "${INSTALL_DIR}/openclaw.json"

echo "OpenClaw head installed."
echo "Edit ${INSTALL_DIR}/openclaw.json to configure your gateway and restart services as needed."