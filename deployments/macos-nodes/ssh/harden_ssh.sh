#!/bin/bash
# Harden SSH configuration on a macOS node.

set -e

SSH_CONFIG="/etc/ssh/sshd_config"

echo "Backing up ${SSH_CONFIG}..."
sudo cp "${SSH_CONFIG}" "${SSH_CONFIG}.bak"

echo "Disabling password authentication..."
sudo sed -i '' 's/^#PasswordAuthentication yes/PasswordAuthentication no/' "${SSH_CONFIG}"

echo "Disabling root login..."
sudo sed -i '' 's/^#PermitRootLogin yes/PermitRootLogin no/' "${SSH_CONFIG}"

echo "Restarting SSH daemon..."
sudo launchctl stop com.openssh.sshd
sudo launchctl start com.openssh.sshd

echo "SSH hardened."