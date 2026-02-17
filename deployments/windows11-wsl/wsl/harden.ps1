<#
    Harden a WSL installation by applying basic security settings.
#>

Write-Host "Applying basic hardening..."

Write-Host "Updating packages..."
wsl sudo apt-get update -y
wsl sudo apt-get upgrade -y

Write-Host "Setting up unattended upgrades..."
wsl sudo apt-get install -y unattended-upgrades
wsl sudo dpkg-reconfigure -plow unattended-upgrades

Write-Host "Hardening complete."