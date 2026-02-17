<#
    Self‑test script for a Windows node.
#>

Write-Host "Running Windows self‑test..."

Write-Host "Checking WSL status..."
wsl --status

Write-Host "Verifying Docker installation..."
docker info | Select-Object -First 5

Write-Host "Self‑test completed."