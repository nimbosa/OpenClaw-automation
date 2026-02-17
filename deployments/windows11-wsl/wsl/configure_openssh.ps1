<#
    Configure OpenSSH within WSL to accept key‑based connections.
#>

$SshConfig = "/etc/ssh/sshd_config"

Write-Host "Backing up sshd_config..."
wsl sudo cp $SshConfig "$SshConfig.bak"

Write-Host "Disabling password authentication..."
wsl sudo sed -i 's/^#PasswordAuthentication yes/PasswordAuthentication no/' $SshConfig

Write-Host "Restarting SSH service..."
wsl sudo service ssh --full-restart

Write-Host "OpenSSH configured."