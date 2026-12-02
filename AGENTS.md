# Bot deployment instructions

For a new VPS member installation, read [BOT-INSTALL-PROMPT.md](BOT-INSTALL-PROMPT.md)
before running any command. Ask the operator for the required non-secret fields
and obtain Telegram/API secrets through the operator's secure input mechanism.
Never print, commit, upload, or echo those secrets. Run the documented checksum
and dry-run gates before applying changes. Stop if the member or container name
already exists, and never delete existing customer data to recover from an error.
