# Secrets and AI agents

How this repository keeps credentials out of reach of AI coding agents, including agents running unattended,
with as little friction as possible for the person at the keyboard.

**Rule:** friction only where the risk is. Everyday work: one Touch ID in the morning. Production and admin
credentials: Touch ID per use. Unattended agents: a separate macOS user that never sees your files, its own
scoped tokens, a network allowlist and phone approval for anything more.

## Commands (`bin/`)

| Command | What it does |
|---|---|
| `secret` | Encrypted vault `~/.secrets.d` (sops + age, key in the Secure Enclave): `init`, `ls`, `set`, `import`, `run GROUP -- cmd`, `unlock`, `lock` |
| `secretd` | Holds unlocked groups in memory for the day; serves leases to the `agent` user (`open`, `status`, `close`, `log`) |
| `agent-secret` | The agent's client for a lease: `ls`, `run`, `exec ACTION`, `request GROUP` |
| `secretd-approve-ha` | Phone approval for standby groups through a Home Assistant notification |
| `agent-run` | Starts an agent with credential-like variables removed from its environment (agent aliases in `.bash_aliases`) |
| `git-secret-scan` | gitleaks before every commit and push (config hooks in `.gitconfig`) |
| `agent-transcript-scrub` | Redacts secrets in agent transcripts; nightly launchd job |
| `rotate-secret` | Rotates vault credentials and their copies; `status`, `due`, `resume`, `adopt`, `remind` (registry in `~/.config/rotate-secret/`) |
| `cred-backup` | Adds credential files to an encrypted disk image before they are changed or deleted |
| `agent-user-setup` | Creates the `agent` user for unattended runs (`sudo … --apply`, `--check`); templates in `agent/user/` |
| `agent-egress` | Network allowlist for the `agent` user with pf (`rules`, `sudo … install`, `status`, `off`); hosts in `agent/egress-allow.txt` |

Rule for any change to a credential file: `cred-backup add PATH` first.

## Documents

| Document | Contents |
|---|---|
| [strategy.md](strategy.md) | Threat model and the layered design: vault, environment, agent user, broker |
| [autonomous-agents.md](autonomous-agents.md) | Recommendation for unattended agent sessions (phases) |
| [rotate-secret-redesign.md](rotate-secret-redesign.md) | Review of the old rotation script and the design of its replacement |
| [research/report.md](research/report.md) | What existed in December 2026 for keeping credentials from agents, compared with this design; notes from the five research tracks beside it |

## Local only (`private/`, never committed)

Machine-specific material lives in `docs/secrets/private/`, which `.gitignore` excludes: the action plan with
the remaining personal steps (start there), the credential inventory, the agent inventory, the Full Disk Access
audit, the inventory scan script and the old `rotate-secret`. Keep a copy in the encrypted backup
(`cred-backup add docs/secrets/private`).
