# mac-sentinel-audit

Read-only macOS integrity and forensic triage script.

What it checks:
- basic system identity
- FileVault status
- Firewall status
- SIP status
- Gatekeeper status
- active network listeners and connections
- launch agents and daemons
- login items
- configuration profiles
- shell startup files
- recent installs
- suspicious writable paths
- DNS and resolver state
- loaded kernel/system extensions where visible
- running processes
- local users
- cron / at persistence locations where readable

This script is designed to be safe and non-destructive.
It does not modify system settings.
It does not require sudo.
Some sections may return partial output if macOS restricts access.
