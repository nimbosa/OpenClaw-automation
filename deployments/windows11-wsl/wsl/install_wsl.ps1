<#
    Install WSL on Windows 11 and prepare the environment.
#>
param(
    [string]$DistroName = "Ubuntu"
)

Write-Host "Enabling required features..."
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux -NoRestart -ErrorAction Stop
Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -NoRestart -ErrorAction Stop

Write-Host "Installing WSL kernel..."
wsl --update

Write-Host "Installing distribution $DistroName..."
wsl --install -d $DistroName

Write-Host "WSL installation complete. Reboot required."