# SSH snippets

## macOS (OpenSSH)

Add these lines to `/etc/ssh/sshd_config` on macOS nodes and restart the daemon:

```
PubkeyAuthentication yes
PasswordAuthentication no
PermitRootLogin no
AllowUsers labuser
```

## Windows (OpenSSH)

For Windows hosts running OpenSSH (either native or inside WSL), append similar settings to `sshd_config`:

```
PasswordAuthentication no
PubkeyAuthentication yes
PermitRootLogin no
Match Address 192.168.1.*
    AllowUsers labuser
```

After editing, restart the SSH service. These snippets disable password logins and restrict access to your lab user.