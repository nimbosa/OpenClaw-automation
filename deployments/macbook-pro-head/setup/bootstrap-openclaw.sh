#!/usr/bin/env bash
# bootstrap-openclaw.sh
# macOS / Linux quick bootstrap for OpenClaw:
# - Verifies Python 3.9–3.11
# - Ensures Node.js, git, build tools (best-effort)
# - Creates venv, clones openclaw, installs deps + Playwright
# - Scaffolds .env

set -euo pipefail

# Default installation directory. Can be overridden via PROJECT_ROOT
PROJECT_ROOT="${PROJECT_ROOT:-$HOME/openclaw-lab}"
# Python executable to use for the virtual environment. Can be overridden via PYTHON_EXE
PYTHON_EXE="${PYTHON_EXE:-python3}"

echo "=== OpenClaw macOS/Linux Bootstrap ==="

# 1) Check Python version
echo
echo "[1/7] Checking Python..."
if ! command -v "$PYTHON_EXE" >/dev/null 2>&1; then
  echo "ERROR: $PYTHON_EXE not found. Install Python 3.11 and re-run." >&2
  exit 1
fi

PY_VER_STR="$($PYTHON_EXE --version 2>&1)"
echo "Detected: $PY_VER_STR"
PY_MAJ=$(echo "$PY_VER_STR" | awk '{print $2}' | cut -d. -f1)
PY_MIN=$(echo "$PY_VER_STR" | awk '{print $2}' | cut -d. -f2)

if [ "$PY_MAJ" != "3" ] || [ "$PY_MIN" -lt 9 ] || [ "$PY_MIN" -gt 11 ]; then
  echo "ERROR: Python 3.9–3.11 required. Found $PY_VER_STR" >&2
  exit 1
fi

# 2) Ensure Node.js and git (best-effort hints, not forced)
echo
echo "[2/7] Checking Node.js and git..."
if ! command -v node >/dev/null 2>&1; then
  echo "WARNING: Node.js not found. Playwright may fail until you install it." >&2
  echo "  macOS (Homebrew):   brew install node" >&2
  echo "  Ubuntu/Debian:      sudo apt-get install nodejs npm" >&2
fi

if ! command -v git >/dev/null 2>&1; then
  echo "ERROR: git not found. Install git and re-run." >&2
  exit 1
fi

# 3) Basic build tools (Linux) / Xcode CLT (macOS) hints
echo
echo "[3/7] Checking basic build tools..."
UNAME_S="$(uname -s)"

if [ "$UNAME_S" = "Darwin" ]; then
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "WARNING: Xcode Command Line Tools not detected." >&2
    echo "Run: xcode-select --install" >&2
  fi
else
  if command -v apt-get >/dev/null 2>&1; then
    if ! dpkg -s build-essential >/dev/null 2>&1; then
      echo "WARNING: 'build-essential' not installed." >&2
      echo "Run: sudo apt-get install build-essential" >&2
    fi
  fi
fi

# 4) Create project root + venv
echo
echo "[4/7] Creating project root and virtual env..."
mkdir -p "$PROJECT_ROOT"
cd "$PROJECT_ROOT"

if [ ! -d "openclaw-env" ]; then
  "$PYTHON_EXE" -m venv openclaw-env
else
  echo "Virtual environment 'openclaw-env' already exists; reusing."
fi

# shellcheck disable=SC1091
source "openclaw-env/bin/activate"

# 5) Upgrade pip + core tools
echo
echo "[5/7] Upgrading pip and installing wheel/setuptools..."
pip install --upgrade pip
pip install wheel setuptools

# 6) Clone OpenClaw + install requirements
echo
echo "[6/7] Cloning OpenClaw and installing Python deps..."

if [ ! -d "openclaw" ]; then
  git clone https://github.com/openclaw/openclaw.git
fi
cd openclaw

BRANCH="$(git rev-parse --abbrev-ref HEAD | tr -d '[:space:]')"
if [ "$BRANCH" != "main" ] && [ "$BRANCH" != "master" ]; then
  git checkout main || true
fi

echo "Installing requirements (this may take several minutes)..."
if ! pip install -r requirements.txt; then
  echo "ERROR: pip install -r requirements.txt failed." >&2
  echo "Common fixes:" >&2
  echo "  - macOS: xcode-select --install" >&2
  echo "  - Ubuntu/Debian: sudo apt-get install build-essential" >&2
  echo "  - If you see 'No matching distribution', ensure Python 3.9–3.11" >&2
  exit 1
fi

# 7) Install Playwright browsers + scaffold .env
echo
echo "[7/7] Installing Playwright Chromium and scaffolding .env..."

if ! python -m playwright install chromium; then
  echo "WARNING: 'python -m playwright install chromium' failed." >&2
  echo "Check Node.js and system browser dependencies." >&2
fi

ENV_PATH=".env"
if [ ! -f "$ENV_PATH" ]; then
  CHROME_PATH_DEFAULT="/usr/bin/google-chrome"
  if [ "$UNAME_S" = "Darwin" ]; then
    CHROME_PATH_DEFAULT="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
  fi
  cat > "$ENV_PATH" <<EOF
OPENAI_API_KEY=your_key_here
CHROME_PATH=$CHROME_PATH_DEFAULT
HEADLESS=false
EOF
  echo "Created .env. Edit OPENAI_API_KEY and CHROME_PATH before running tests."
else
  echo ".env already exists; not overwriting."
fi

echo
echo "Verifying OpenClaw CLI..."
if ! python -m openclaw.cli --version; then
  echo "INFO: Installing OpenClaw in editable mode..." >&2
  pip install -e .
  if ! python -m openclaw.cli --version; then
    echo "ERROR: openclaw CLI still not available. Check Python path and venv activation." >&2
    exit 1
  fi
fi

echo
echo "Bootstrap complete."
echo "Next steps:"
echo "1) Edit $(pwd)/.env and set your real OPENAI_API_KEY."
echo "2) Test: python -m openclaw.cli test"