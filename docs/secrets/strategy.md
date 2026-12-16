# Credentials on a macOS workstation: strategy

Goal: an agent running in yolo mode cannot use a credential unless you approved it: at that moment when you are
at the Mac (interactive sessions), or in advance, for that session and that purpose only, when agents run alone
(autonomous sessions, below).
Inventory of what is in plain text today: `private/inventory-2026-12-15.md` (local only) (984 files, paths only).

## The rule that decides everything

**Anything your macOS account can read without a prompt, every agent can read.** Agents run as you. Hiding a
file, renaming it, or putting it in an encrypted bundle that mounts at login does not change that: once the bundle
is mounted it is an ordinary folder. FileVault already encrypts the disk at rest, so a login-mounted bundle adds
almost nothing.

So the target is: **no usable credential sits in a readable file or in the shell environment.** Each one lives in
a store that asks you (Touch ID or a dialog) when it is used, and is handed only to the one command that needs it.

## What exposes credentials today (from the inventory)

1. **`~/.bash_profile` sources `~/.secrets` into every shell.** Every agent inherits 16 secrets in its
   environment (Cloudflare, OpenAI, Homebrew GitHub token, work app tokens, Oracle passwords, `BW_SESSION`), and Codex
   writes them into `~/.codex/shell_snapshots`. This is the largest leak.
2. **`BW_SESSION` is exported.** When it holds a live session key, any process can read the whole Bitwarden vault.
3. **Agent transcripts hold secrets** they saw: GitHub tokens in `~/.claude/projects`, Anthropic and Google keys
   in `~/.gemini/antigravity-cli/brain`, tokens in Codex shell snapshots (252 files in that group).
4. **Copies:** 9 `~/.secrets.bak-*` files, `.bash_local` backups, `~/.config.bak` (gcloud, glab, Copilot tokens),
   `~/.dotfiles-backup-*`.
5. **32 SSH private keys** in `~/.ssh`, readable by every process.
6. **Tool credential files:** gcloud, Azure, AWS, Kamal, gh, glab, regctl, Lunch Money, Home Assistant, ACME and
   TLS keys, work app keys.
7. **Project `.env` files and keys** in `/opt/apps` (602 files; many are local-only test values).

## Design: three tiers

| Tier | What | Where it lives | How a command gets it | Approval |
|---|---|---|---|---|
| 1. Crown jewels | Cloud and DNS admin (Cloudflare, AWS, Azure, gcloud), production databases, TLS and ACME private keys, signing keys, work app production tokens, Bitwarden itself | `~/.secrets.d/<domain>.env`, encrypted with **sops + age**, the age key in the **Secure Enclave** (`age-plugin-se`) | `secret run <domain> -- <command>` decrypts into that command's environment only | **Touch ID every time** |
| 2. SSH | All SSH keys | **Bitwarden SSH agent** (desktop 2026.11 has it); key files deleted from `~/.ssh` | `ssh`, `git`, `rsync` as usual through `SSH_AUTH_SOCK` | Bitwarden asks per use (or per session, your choice) |
| 3. Daily dev tooling | `gh`, `glab` with **fine-grained, least-privilege** tokens; local-only `.env` values for dev containers | Tool's own Keychain storage (`gh auth login` without `--insecure-storage`, `glab` keyring); local `.env` with test values only | Directly | None: agents may use these. Scope them so the worst case is small |

Why sops + age-plugin-se for tier 1: it is your "aligned structure, encrypted" idea, but decryption happens per
command with Touch ID instead of at login. The files can sit in a git repo or sync through Syncthing safely; the
key never leaves the Secure Enclave and cannot be copied, even by an agent with full file access. Bitwarden stays
the master copy and the recovery path (a second age recipient kept in Bitwarden for restore).

### Layout

```
~/.secrets.d/                 # sops-encrypted, safe to sync and back up
  cloudflare.env              # one token per zone: CLOUDFLARE_EXAMPLE_COM_TOKEN, ...
  work.env                     # WORK_API_TOKEN, WORK_INTAKE_API_TOKEN, WORK_NM_API_TOKEN, ...
  oracle.env                  # ORACLE_SYSTEM_PASSWORD, ORACLE_WORK_PASSWORD
  openai.env
  homebrew.env
  aws.env, azure.env, gcloud/  # or SSO / short-lived logins instead (below)
  keys/                       # TLS, ACME, work app private keys, sops-encrypted
  .sops.yaml                  # recipients: Secure Enclave key + recovery key
~/bin/secret                  # `secret run <name> -- cmd`, `secret edit <name>`, `secret ls`
```

Naming: one file per service, `UPPER_SNAKE` variable names the tools already expect. Projects keep a
`.env.example` and get real values through `secret run` or a `.envrc` that calls it (direnv), never a plain `.env`.

A credential's name at the service (the token's name in the provider's dashboard) is its name where it is stored, so
the dashboard says where to find and update each one:

| Stored in | Name style | Example |
|---|---|---|
| vault (an environment variable) | `UPPER_SNAKE`, scope in the name | `CLOUDFLARE_EXAMPLE_COM_TOKEN` |
| macOS keychain (`security -s`) | `lower-kebab` service name | `cloudflare-company-infra-token` |
| a server's file | `service-scope-purpose` | `cloudflare-example-com-certbot` |

One token per scope (a zone, a project): never one account-wide token shared by unrelated projects. A token in the
dashboard that matches no stored name is unused: delete it.

### Cloud CLIs that keep their own token files

| Tool | Change |
|---|---|
| AWS | SSO (`aws sso login`, short-lived) or `aws-vault` with the Keychain backend; delete static keys in `~/.aws/credentials` |
| Azure | `az login` tokens expire; log out (`az logout`) when not working on Azure; no service-principal secrets in files |
| gcloud | User login only, `gcloud auth revoke` when done; service-account JSON keys move to tier 1 |
| Kamal | `.kamal/secrets` reads from `secret run` / sops instead of literal values |
| Docker | `credsStore: osxkeychain` |

## Guardrails for agents (defence in depth, not the main control)

Claude Code (from the docs, checked 2026-12-15):

- **Deny rules hold in every mode, including bypassPermissions** ([permission modes](https://code.claude.com/docs/en/permission-modes.md)).
  Add `Read(~/.secrets.d/**)`, `Read(~/.ssh/**)`, `Read(~/.config/gcloud/**)` etc. to `permissions.deny` in
  `~/.claude/settings.json`. Limit: Bash deny rules match command text, and `Read(...)` rules do not stop indirect
  reads (`grep -r`, a script opening the file) ([permissions](https://code.claude.com/docs/en/permissions.md)).
- **Sandbox:** `sandbox.enabled: true` with `sandbox.credentials.files` (path + `"mode": "deny"`) and
  `sandbox.credentials.envVars`; `~/.ssh` and `~/.aws` are hidden from sandboxed commands by default. Set
  `sandbox.allowUnsandboxedCommands: false`, otherwise bypass mode can approve an unsandboxed retry. The docs say
  the sandbox "isn't a security boundary" ([sandbox setup](https://code.claude.com/docs/en/sandbox-setup.md)).
- **Environment:** start `claude` with `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`, which strips credential-like variables
  from Bash, hook and MCP subprocesses (GitHub tokens are kept) ([env vars](https://code.claude.com/docs/en/env-vars.md)).
- **PreToolUse hook** that blocks any command touching `~/.secrets.d` or calling `secret`/`sops`/`bw` without you:
  a blocking hook runs before permission rules. Whether bypass mode skips hooks is not stated: test it. Hooks fail
  open on timeout ([hooks](https://code.claude.com/docs/en/hooks.md)).

Codex: set `shell_environment_policy` so it starts from a clean environment and does not inherit `*_TOKEN`,
`*_KEY`, `*_SECRET`, `*_PASSWORD`; turn off shell snapshots if they keep the environment.

These help, but the tier design is what makes it hold: a rule can be misconfigured or bypassed by a creative
command; a Touch ID prompt cannot be clicked by an agent.

## Autonomous sessions (nobody there to approve)

The recommendation, with a phased rollout and tests: [autonomous-agents.md](autonomous-agents.md). This section is
the design behind it.

Touch ID per use only works when you are at the Mac. For agents that run alone (overnight, while you travel,
scheduled jobs), approval has to move **before** the session (you grant a lease) or **out of band** (your phone),
and the agent should get **capabilities, not secrets** wherever possible.

### 1. Run autonomous agents as a separate macOS user

Create a standard user `agent` and run autonomous sessions as that user (`sudo -u agent -i`, or a launchd job with
`UserName` `agent`). It gets its own home and Claude/Codex config and works on its own clones in `~agent/work`,
pushing branches you review; it has no access to your home folder or `/opt/apps`. Unix permissions then do what no harness rule
can: everything still in plain text under your home folder (`~/.ssh`, `~/.config`, transcripts, backups) is unreadable to
it, whatever command it runs. This one step makes the leftover plain-text files irrelevant for autonomous runs.

What it still reaches: the project folders you share with it. That is why production `.env` files and keys must
leave `/opt/apps` (migration step 6) before the `agent` user gets those folders.

### 2. A secret broker the agent can ask, but not read

A small daemon, `secretd`, runs as your user (or a third user that owns `~/.secrets.d`) and listens on a Unix socket
that the `agent` user may connect to. It holds nothing until you open a lease, and it never hands out a value
outside a lease:

```
# before you leave (Touch ID decrypts the groups the lease needs, into secretd's memory only)
secretd open --for 10h --raw github-agent --action dns-read=cloudflare --standby staging \
    --approver secretd-approve-ha

# inside the autonomous session, as the agent user
agent-secret exec dns-read list example.org   # an action: secretd runs it, returns only the output
agent-secret run github-agent -- gh pr create ...   # a raw value, only for *-agent groups, only to this command
agent-secret request staging "why"           # a standby group: your phone decides

secretd log 50     # what was used, when, by which command (names only)
secretd close      # or it ends at the TTL
```

Rules secretd enforces:

- **Capabilities first.** A grant is a named action (`dns-read`, `deploy-staging`, `db-backup-check`) backed by a
  script you wrote and reviewed in `~/.secrets.d/actions/`. secretd runs it with the secret in that script's
  environment and returns only stdout and the exit code. The agent never sees the token, so it cannot copy it,
  log it into a transcript, or reuse it elsewhere.
- **Raw values only where a tool needs them** (`gh`, `git push`), only for grants you marked `raw`, and only for
  agent identities (section 3), never for your own crown-jewel tokens.
- **Every lease has a TTL, a list of grants and optional use counts.** Nothing outside the lease is decryptable:
  the Secure Enclave key stays behind Touch ID, and you are not there.
- **Every use is logged** to `~/.secrets.d/audit.log` and sent to Home Assistant (sensor plus a daily summary), so
  you see afterwards exactly what was used.

### 3. Agent identities: purpose-made, least-privilege credentials

Autonomous sessions never use your own admin tokens. For each service they need, create a separate credential
that can do only that job, expires on its own, and can be revoked without touching yours:

| Service | Agent credential |
|---|---|
| GitHub | Fine-grained PAT (or a GitHub App) limited to the listed repos: contents and pull requests read/write, no admin, no workflows, 30-day expiry |
| GitLab | Project access token per project, `developer` role, expiry date |
| Cloudflare | API token scoped to one zone, DNS read (and DNS edit only where a job needs it), IP-restricted to the home address |
| work app / app APIs | Staging tokens only; production stays interactive |
| Cloud (AWS, Azure, gcloud) | A role or service principal with only the needed actions, short-lived credentials issued by secretd per lease |
| SSH | A separate key for the agent user, `restrict` + forced command in `authorized_keys` on each server |

### 4. When the agent needs something not in the lease: ask your phone

The agent calls `secret request <grant> --why "..."`. secretd sends an **actionable notification** to your phone
through the Home Assistant companion app (Allow for 1 hour / Deny), with the action set to require unlocking the
phone (Face ID). No answer within the timeout means **deny**; the agent records the blocked step and carries on
with other work. Allow adds that one grant to the open lease, still subject to the TTL and audit.

### 5. Never grantable while you are away

Bitwarden (master password, session key, vault export), cloud root or owner accounts, production database admin,
TLS/ACME and signing private keys, domain registrar, banking and payment credentials. These stay interactive-only:
Touch ID at the Mac, every time.

### 6. Harness settings for the `agent` user

The guardrails above, set in the `agent` user's own `~/.claude/settings.json`, plus:
`permissions.deny` for `Bash(security *)` (it must not read the keychain; it cannot open leases anyway, as
secretd's owner socket is in your closed home folder), `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`, and the sandbox with `allowUnsandboxedCommands: false`. Better
still for long unattended runs: run the session in a VM or a cloud sandbox and give it only the lease socket.

### Interactive vs autonomous, side by side

| | You at the Mac | Agents alone |
|---|---|---|
| Runs as | your user | `agent` user (or a VM) |
| Can read your home folder | yes (that is why secrets must not be there in plain text) | no |
| Tier-1 secrets | `secret run`, Touch ID per use | only through an open lease; capabilities, not values |
| Credentials | your own | agent identities, scoped and expiring |
| Anything else | approve on the spot | phone notification; no answer = deny |
| Record | shell history | `audit.log` + Home Assistant |

## Working through the dotfiles repo

Shell startup, the `~/.secrets` template and the installer live in this repository
(public, used on macOS and Linux hosts including work-provisioned ones). Its rules
(`AGENTS.md`, `SECURITY.md`) apply to every change: no secrets, personal paths, host or account names in tracked
files; the installer never prompts; `--dry-run` writes nothing; a second run changes nothing; `test/dry-run.sh`,
`test/idempotence.sh`, shellcheck and cspell pass.

What goes where:

| Change | In dotfiles (tracked, generic) | Local to this Mac (not tracked) |
|---|---|---|
| Stop the environment leak | `.bash_profile`: stop sourcing `~/.secrets` (line 50); print a one-line notice when `~/.secrets` still exists so other machines notice | Remove `BW_SESSION` from `~/.secrets` |
| `secret` command | `bin/secret` linked to `~/.local/bin/secret`: `run`, `edit`, `ls`, `import` (splits an old `~/.secrets` into `~/.secrets.d/<service>.env`). Backends: Secure Enclave (`age-plugin-se`) on macOS, an age identity with a passphrase on Linux | The Secure Enclave key; the recovery key in Bitwarden |
| Vault layout | `.secrets.d.template/` (`.sops.yaml` with placeholder recipients, `README`); `TEMPLATES` in `install/links.sh` seeds `~/.secrets.d` once, mode 700, instead of `~/.secrets` | `~/.secrets.d/*.env` and `.sops.yaml` with the real recipients |
| Packages | `Brewfile`: `age-plugin-se` (macOS); `sops` and `age` are already managed | |
| Installer backups | `install/links.sh` backs up only the config files it links into `~/.dotfiles-backup-*`; make sure no file holding secrets is ever among them | Delete old `~/.dotfiles-backup-*` after `cred-backup add` |
| Docs | `SECURITY.md` "Secrets Handling" rewritten for `~/.secrets.d` and `secret run`; `README.md`; `CHANGELOG.md` | |
| Agent guardrails | Optional: a generic deny-list snippet (`~/.secrets.d/**`, `~/.ssh/**`) for agent settings | `~/.claude/settings.json`, Codex config, the `agent` user (not dotfiles) |

Order matters for other machines: ship `secret` and `~/.secrets.d` in the same release that stops sourcing
`~/.secrets`, with `secret import` documented, so a machine that pulls the change has a way forward the same day.

## Migration order

1. **Stop the environment leak** (dotfiles, see above): `.bash_profile` stops sourcing `~/.secrets`; drop `BW_SESSION`. Back up first with `bin/cred-backup add`.
2. Install `age-plugin-se`, create the Secure Enclave key and a recovery key (into Bitwarden), write `~/bin/secret`.
3. Move `~/.secrets` into `~/.secrets.d/*.env` (sops), test `secret run`, then delete `~/.secrets` and its 9 backups.
4. SSH keys into the Bitwarden SSH agent; delete the key files.
5. Cloud CLIs as in the table; `gh` and `glab` re-login into the Keychain with fine-grained tokens.
6. `/opt/apps` production `.env` files and keys into `~/.secrets.d` or per-project sops files.
7. Clean up: `~/.config.bak`, `~/.dotfiles-backup-*`, `.bash_local.bak-*`, `~/.agent-env-backups`, agent
   transcripts and snapshots that contain secrets.
8. Rotate everything that was ever in the shell environment or in a transcript (list in the inventory).
9. Re-run `secret_scan.py`; the goal is only tier-3 entries left.

Then, for autonomous sessions:

10. Create the `agent` macOS user; share only the project folders it works on.
11. Create agent identities (GitHub fine-grained PAT, Cloudflare zone token, GitLab project tokens, staging tokens).
12. Build `secretd`: leases, capability scripts in `~/.secrets.d/actions/`, raw grants, audit log, TTL and kill switch.
13. Home Assistant actionable notification for `secret request` (unlock required, timeout = deny).
14. Harness settings for the `agent` user; test that it cannot read your home folder, open a lease, or reach the keychain.
15. Dry run: one overnight session with a small lease; read the audit log the next morning.
