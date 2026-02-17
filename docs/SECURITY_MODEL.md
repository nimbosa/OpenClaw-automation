# Security model

The system relies on token‑based authentication and a strict allowlist.

- **Token auth:** Every command sent to OpenClaw must include a valid token.
- **WhatsApp allowlist:** Only numbers listed in `openclaw.json` may control the system.
- **Sandboxing:** All commands run in restricted environments; no silent elevation.
- **Elevation rules:** Explicit approval is required for any privileged operation.

Additional controls:

- **Workspace access:** agents execute in sandboxes with read‑only access to the workspace (`workspaceAccess: ro`). They cannot write outside designated paths.
- **mDNS discovery:** the head announces its presence and discovers nodes via mDNS on the LAN; nodes only accept connections from the head’s IP.

To change the WhatsApp admin number without editing `openclaw.json`, set the `WHATSAPP_ADMIN` environment variable before starting the gateway. The gateway will override the default allowlist with this number.