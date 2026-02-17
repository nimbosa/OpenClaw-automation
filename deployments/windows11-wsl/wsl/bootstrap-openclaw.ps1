<#
  bootstrap-openclaw.ps1
  Windows 10/11 Pro quick bootstrap for OpenClaw:
  - Verifies Python 3.9–3.11
  - Installs Chocolatey + Node.js LTS + Git if missing
  - Warns about Microsoft C++ Build Tools if missing
  - Creates virtual environment, clones OpenClaw, installs dependencies and Playwright
  - Scaffolds .env file for configuration
#>

param(
  [string]$ProjectRoot = "$HOME\openclaw-lab",
  [string]$PythonExe   = "python"
)

Write-Host "=== OpenClaw Windows Bootstrap ===" -ForegroundColor Cyan

# 0) Execution policy sanity
try {
  $policy = Get-ExecutionPolicy -Scope CurrentUser
  if ($policy -eq "Restricted") {
    Write-Warning "ExecutionPolicy is Restricted. Temporarily setting to RemoteSigned for this session."
    Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
  }
} catch { }

# 1) Check Python version (3.9–3.11 only)
Write-Host "`n[1/7] Checking Python..." -ForegroundColor Yellow
$pythonOk = $false
try {
  $pyVersionOutput = & $PythonExe --version 2>&1
  Write-Host "Detected: $pyVersionOutput"
  if ($pyVersionOutput -match "Python (\d+)\.(\d+)\.(\d+)") {
    $maj = [int]$Matches[1]
    $min = [int]$Matches[2]
    if ($maj -eq 3 -and $min -ge 9 -and $min -le 11) {
      $pythonOk = $true
    }
  }
} catch {
  Write-Host "Python not found on PATH."
}

if (-not $pythonOk) {
  Write-Error "Python 3.9–3.11 is required. Install 3.11 from python.org and re-run this script."
  exit 1
}

# 2) Ensure Chocolatey + Node.js LTS + Git
Write-Host "`n[2/7] Ensuring Node.js LTS and Git via Chocolatey..." -ForegroundColor Yellow

function Ensure-Choco {
  if (!(Get-Command choco -ErrorAction SilentlyContinue)) {
    Write-Host "Chocolatey not found. Installing..."
    Set-ExecutionPolicy Bypass -Scope Process -Force
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
    iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
  } else {
    Write-Host "Chocolatey already installed."
  }
}

Ensure-Choco

choco install nodejs-lts git -y --no-progress

# 3) Quick C++ build tools check (cannot fully automate, but can warn)
Write-Host "`n[3/7] Checking for Microsoft C++ Build Tools (approximate check)..." -ForegroundColor Yellow
$cl = Get-Command cl.exe -ErrorAction SilentlyContinue
if (-not $cl) {
  Write-Warning "Microsoft C++ Build Tools may be missing. If 'pip install -r requirements.txt' fails with C++ errors,"
  Write-Warning "install from: https://visualstudio.microsoft.com/visual-cpp-build-tools/ (Desktop development with C++)."
}

# 4) Create project root and virtual environment
Write-Host "`n[4/7] Creating project root and virtual env..." -ForegroundColor Yellow

if (!(Test-Path $ProjectRoot)) {
  New-Item -ItemType Directory -Path $ProjectRoot | Out-Null
}
Set-Location $ProjectRoot

if (!(Test-Path ".\openclaw-env")) {
  & $PythonExe -m venv openclaw-env
} else {
  Write-Host "Virtual environment 'openclaw-env' already exists; reusing."
}

$venvActivate = ".\openclaw-env\Scripts\Activate.ps1"
if (!(Test-Path $venvActivate)) {
  Write-Error "Could not find venv activation script at $venvActivate"
  exit 1
}

Write-Host "Activating virtual environment..."
. $venvActivate

# 5) Upgrade pip + core tools
Write-Host "`n[5/7] Upgrading pip and installing wheel/setuptools..." -ForegroundColor Yellow
pip install --upgrade pip
pip install wheel setuptools

# 6) Clone OpenClaw and install dependencies
Write-Host "`n[6/7] Cloning OpenClaw and installing Python deps..." -ForegroundColor Yellow

if (!(Test-Path ".\openclaw")) {
  git clone https://github.com/openclaw/openclaw.git
}
Set-Location ".\openclaw"

# Ensure main branch
$branch = (git rev-parse --abbrev-ref HEAD).Trim()
if ($branch -ne "main" -and $branch -ne "master") {
  git checkout main 2>$null
}

Write-Host "Installing requirements (this may take several minutes)..."
pip install -r requirements.txt

if ($LastExitCode -ne 0) {
  Write-Warning "pip install -r requirements.txt reported errors."
  Write-Warning "If you see 'Microsoft Visual C++ 14.0 or greater is required', install Build Tools and rerun this script."
  exit 1
}

# 7) Install Playwright browsers + scaffold .env
Write-Host "`n[7/7] Installing Playwright Chromium and scaffolding .env..." -ForegroundColor Yellow

# Try playwright via module first (safer in venv)
python -m playwright install chromium

# Scaffolding .env if missing
$envPath = ".\.env"
if (!(Test-Path $envPath)) {
  @"
OPENAI_API_KEY=your_key_here
CHROME_PATH=C:\Program Files\Google\Chrome\Application\chrome.exe
HEADLESS=false
"@ | Out-File -FilePath $envPath -Encoding utf8
  Write-Host "Created .env. Edit OPENAI_API_KEY and CHROME_PATH before running tests."
} else {
  Write-Host ".env already exists; not overwriting."
}

# Version check
Write-Host "`nVerifying OpenClaw CLI..."
python -m openclaw.cli --version

Write-Host "`nBootstrap complete." -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "1) Edit $envPath and add your real OPENAI_API_KEY."
Write-Host "2) Test: python -m openclaw.cli test"