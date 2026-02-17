# Command grammar

Commands accepted by the gateway follow a strict grammar.

- Format: `verb target [--option value]`.
- Examples:
  - `backup node-01 --retain 5`
  - `rotate-logs node-02`
  - `health-check all`

Unexpected tokens are rejected to prevent injection.