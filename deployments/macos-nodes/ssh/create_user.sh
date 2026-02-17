#!/bin/bash
# Create a dedicated user for lab operations on a macOS node.

set -e

USER_NAME="${1:-labuser}"

echo "Creating user ${USER_NAME}..."
sudo sysadminctl -addUser "${USER_NAME}" -password "-"
sudo dscl . -create "/Users/${USER_NAME}" UserShell /bin/bash
sudo dscl . -create "/Users/${USER_NAME}" RealName "Lab User"
sudo dscl . -create "/Users/${USER_NAME}" UniqueID "$(dscl . -list /Users UniqueID | awk '{print $2}' | sort -n | tail -1 | awk '{print $1+1}')"
sudo dscl . -create "/Users/${USER_NAME}" PrimaryGroupID 20
sudo createhomedir -c -u "${USER_NAME}" > /dev/null

echo "User ${USER_NAME} created."