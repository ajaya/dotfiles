# Secrets and AI agents

How this repository keeps credentials out of reach of AI coding agents, including agents running unattended,
with as little friction as possible for the person at the keyboard.

**Rule:** friction only where the risk is. Everyday work: one Touch ID in the morning. Production and admin
credentials: Touch ID per use. Unattended agents: a separate macOS user that never sees your files, its own
scoped tokens, a network allowlist and phone approval for anything more.

## 101: how it fits together

### The problem

An AI coding agent runs commands as you. Anything you can read, it can read: environment variables, `~/.aws`,
`~/.docker/config.json`, shell history, a `.env` file. Deny rules in the agent's settings stop its file tools, not
`cat` through its shell. So the design does not try to hide secrets from a process running as you; it keeps them
**out of the places such a process looks**, and gives unattended agents **a different user** altogether.

### Where credentials live

```mermaid
flowchart LR
    subgraph you["Your macOS user"]
        vault["Vault ~/.secrets.d<br/>sops + age, one file per group<br/>names readable, values encrypted"]
        se["Secure Enclave key<br/>(Touch ID per decrypt)"]
        kc["macOS keychain<br/>tool tokens: Docker logins,<br/>glab, gh, Terraform items"]
        secretd["secretd<br/>unlocked groups, in memory only"]
    end
    subgraph agentUser["macOS user 'agent' (unattended runs)"]
        agent["Agent process<br/>own HOME, own scoped tokens"]
    end
    provider["Providers<br/>GitHub, GitLab, Cloudflare, ..."]

    se -- decrypts --> vault
    vault -- "secret unlock (Touch ID)" --> secretd
    secretd -- "lease: only what you granted" --> agent
    kc -. "read by the tool itself" .-> provider
    vault -. "rotate-secret checks and rotates" .-> provider
```

| Where | What | Plain text on disk? |
|---|---|---|
| Vault (`~/.secrets.d/GROUP.env`) | API tokens you pass to commands: `secret run GROUP -- cmd` | No: encrypted to the Secure Enclave key |
| Keychain | Tokens a tool reads itself (Docker `credsStore: osxkeychain`, `glab`, `gh`, `security find-generic-password` in scripts) | No |
| Shell environment | Nothing. `agent-run` also strips credential-like variables before an agent starts | — |
| Repositories | Nothing. `git-secret-scan` (gitleaks) blocks commits and pushes that contain one | — |

### A normal day (you at the keyboard)

```mermaid
sequenceDiagram
    actor You
    participant secret
    participant secretd
    participant Vault as Vault (encrypted)
    participant Tool as A command, e.g. terraform

    You->>secret: secret unlock (morning)
    secret->>Vault: decrypt groups in $SECRET_UNLOCK
    Note over Vault: Touch ID once
    Vault-->>secretd: values held in memory until the time is up or the screen locks
    You->>secret: secret run cloudflare -- terraform plan
    secret->>secretd: is "cloudflare" unlocked?
    alt unlocked
        secretd-->>secret: values
    else locked, or listed in always-ask
        secret->>Vault: decrypt now (Touch ID)
    end
    secret->>Tool: start it with the values in ITS environment only
    Tool-->>You: output; the values end with the process
```

Shortcuts: `SECRET_WRAP` in `~/.bash_local` wraps tools so `gh` or `brew` get their token without typing
`secret run`. Groups listed in `~/.secrets.d/always-ask` (production, admin) are never unlocked: every use asks.

### AI agents in your session

```mermaid
flowchart TD
    start["You start an agent through agent-run"] --> strip["Environment scrubbed:<br/>*_TOKEN, *_KEY, *_PASSWORD, ... removed"]
    strip --> agent["Agent works as you"]
    agent -->|"needs a credential"| ask["It asks you; you run<br/>secret run GROUP -- cmd<br/>(the agent is denied secret run/unlock/set)"]
    agent -->|"tries to read the vault folder,<br/>keychain or rotate-secret config"| deny["Deny rules refuse"]
    agent -->|"git commit / push"| scan["git-secret-scan blocks<br/>anything that looks like a secret"]
    agent --> transcript["Transcript on disk"] --> scrub["agent-transcript-scrub<br/>redacts secrets nightly"]
```

Deny rules are a guardrail, not a wall: the real protection is that nothing readable holds a secret.

### Unattended agents (nobody at the keyboard)

```mermaid
flowchart LR
    you["You, before leaving:<br/>secretd open --for 10h<br/>--raw github-agent<br/>--action deploy=staging<br/>--standby cloudflare"] --> secretd

    subgraph agentUser["user 'agent'"]
        a["Agent"] --> client["agent-secret"]
    end

    client -- "raw: its own scoped token" --> secretd
    client -- "exec ACTION: the broker runs a<br/>reviewed script; agent sees output only" --> secretd
    client -- "request a standby group" --> secretd
    secretd -- "standby request" --> phone["Phone notification<br/>(secretd-approve-ha)"]
    phone -- "Allow: 1-hour grant<br/>Deny or no answer: refused" --> secretd
    secretd --> log["audit.log<br/>names only, never values"]
    a -. "network" .-> egress["agent-egress: pf allowlist<br/>only listed hosts"]
```

| Grant | The agent gets | Use for |
|---|---|---|
| `--raw GROUP` | The values (only groups named `*-agent`: tokens made for the agent, scoped and expiring) | Its own GitHub or model API token |
| `--action NAME=GROUP` | Output of a reviewed script in `~/.secrets.d/actions/` that uses the values | Anything powerful: deploys, DNS changes |
| `--standby GROUP` | Nothing until you tap Allow on your phone, then 1 hour of raw access | The rare "I need X" at 2 a.m. |
| `never-grant` file | Never, whatever is asked | Banking, root credentials |

### Rotating a credential

```mermaid
flowchart LR
    status["rotate-secret status<br/>VALID / INVALID / ? per credential"] --> pick["rotate-secret ID"]
    pick --> check["1 check the current value"]
    check --> create["2 new value: provider API,<br/>or you paste one"]
    create --> verify["3 check the new value works"]
    verify --> swap["4 replace it in the vault<br/>(old kept as NAME__PREV)"]
    swap --> copies["5 update copies:<br/>glab, gh, Docker, files"]
    copies --> revoke["6 revoke the old value"]
    revoke --> done["state.json: rotated date;<br/>remind warns before expiry"]
    check -. "stops safely at any step;<br/>rotate-secret resume ID" .-> pick
```

The registry (`~/.config/rotate-secret/credentials.toml`) says what each credential is, never its value.

### Naming: the dashboard tells you where a token lives

A token's name at the provider is its name where it is stored, and each token covers one scope:

| Stored in | Name style | Example |
|---|---|---|
| Vault | `group/UPPER_SNAKE` | `cloudflare/CLOUDFLARE_EXAMPLE_COM_TOKEN` |
| Keychain | `lower-kebab` | `cloudflare-company-infra-token` |
| A server's file | `service-scope-purpose` | `cloudflare-example-com-certbot` |

A token at the provider that matches no stored name is unused: delete it.

## Setting up

### The vault on a new machine

```bash
secret init --recovery age1...           # once; keep the recovery key's private half offline
secret set github GH_TOKEN               # hidden prompt, or: printf %s "$value" | secret set github GH_TOKEN
secret import cloudflare ~/.secrets      # move an old plain-text file in ($VAR and $(...) lines are named, not copied)
secret ls                                # groups and names, never values
```

A machine without a vault still loads `~/.secrets` from `.bash_profile` and says so; once the vault exists it is no
longer loaded. Import it, then delete it (after `cred-backup add ~/.secrets`).

### Daily settings (`~/.bash_local` and `~/.secrets.d`)

| Setting | Effect |
|---|---|
| `SECRET_UNLOCK="github cloudflare"` | Groups `secret unlock` opens with one Touch ID, until `--for` runs out (default 10h), the screen locks or `secret lock` |
| `SECRET_WRAP="brew:github?"` | Wraps a tool so it fetches its group itself (`?`: only when unlocked, never ask) |
| `FLARECTL_TOKEN_VAR=CLOUDFLARE_EXAMPLE_COM_TOKEN` | Which zone token from the `cloudflare` group `flarectl` gets |
| `~/.secrets.d/always-ask` | Groups never unlocked: every use asks (production, admin) |
| `~/.secrets.d/never-grant` | Groups never served to an unattended agent |

### AI agents in your session

`claude`, `codex`, `agy`, `gemini`, `copilot`, `pi`, `opencode`, `hermes` and `grok` are aliases for `agent-run <agent>`,
which removes credential-like variables and sets `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`. `AGENT_RUN_KEEP="NAME ..."`
keeps a variable; `AGENT_RUN_VERBOSE=1` names what was removed. When an agent needs a credential, you run the
`secret run` command (agents are denied `secret run`, `unlock` and `set`).

Leaks are caught twice: `git-secret-scan` (gitleaks) runs before every commit and push, and
`agent-transcript-scrub` redacts agent transcripts nightly at 03:30 (log `~/Library/Logs/agent-transcript-scrub.log`;
[scheduled jobs](../install.md#scheduled-jobs-macos)).

Without gitleaks, `git-secret-scan` blocks the commit instead of skipping the scan. For one command you can opt out
with `SKIP_SECRET_SCAN=1 git commit ...` (agents are denied it). `GIT_SECRET_SCAN_GITLEAKS=/path` pins the gitleaks
binary the scan runs; `agent-user-setup` sets it for the agent's copy.

### Your first unattended night

All of this is opt-in: `install.sh` never creates the `agent` user, changes folder permissions or loads egress
rules. Nothing below happens until you run it.

Once:

1. In `~/.bash_local`, list the folders besides your home folder that hold your code, colon-separated:
   `export AGENT_PRIVATE_DIRS="/path/to/projects"`. `bin/agent-user-setup --dirs` shows the result (no sudo).
   Each must be an existing folder you own, not a system folder, or the script stops before changing anything.
2. `sudo bin/agent-user-setup` to preview, `--apply` to create the `agent` user (keep its password in your password
   manager), `--check` to verify.
3. `sudo bin/agent-egress install`: the agent reaches only the hosts in `agent/egress-allow.txt`.
4. The agent's own token, scoped and expiring: for example a GitHub fine-grained token for the repositories it may
   change (Contents and Pull requests read/write), stored with `secret set github-agent GH_TOKEN`.
5. Its Claude login: `sudo -iu agent`, `claude`, `/login`; then `gh auth setup-git`; `exit`.
6. Phone approval: settings in `~/.config/secretd/approve-ha.env`; test with
   `SECRETD_APPROVE_TIMEOUT=120 secretd-approve-ha test "try" 1; echo $?` and tap Allow (prints `0`). `HA_URL` must
   be `https://` (plain `http://` only for `localhost` or `127.0.0.1`, or with `HA_ALLOW_HTTP=1`).

What steps 2 and 3 change on the machine (each prints what it runs; without `--apply`, `agent-user-setup` only
shows it):

| Command | Changes |
|---|---|
| `sudo bin/agent-user-setup --apply` | Creates the hidden standard user `agent` (home `/Users/agent`) and `/Users/agent/work`. Sets `chmod 700` on your home folder and each folder in `AGENT_PRIVATE_DIRS`, so other users cannot read them. Installs the agent's `.claude/settings.json` and `.codex/config.toml` from `agent/user/` (mode 600, owned by `agent`) and a global Git identity for `agent`. Installs root-owned copies of the scan and of gitleaks as `/usr/local/libexec/agent-git-secret-scan` and `/usr/local/libexec/agent-gitleaks`, writes `/etc/gitconfig.agent` (pre-commit and pre-push hooks) and includes it from the system Git config for repositories under `/Users/agent` only. It copies the `gitleaks` on your PATH; if that is a mise shim, set `AGENT_GITLEAKS=/path/to/gitleaks` to name the real binary |
| `sudo bin/agent-egress install` | Copies itself to `/usr/local/libexec/agent-egress/agent-egress` and the allowlist to `/etc/agent-egress/allow.txt`, writes the LaunchDaemon `/Library/LaunchDaemons/local.agent-egress.plist` (refreshes the rules at boot and every 30 minutes; log `/var/log/agent-egress.log`), and loads the `pf` rules for the `agent` user under the `com.apple/agent-egress` anchor. `sudo bin/agent-egress off` removes the rules and the LaunchDaemon; the copied files stay |

`sudo bin/agent-user-setup --check` verifies the result and changes nothing.

Each night:

```bash
secretd open --for 10h --raw github-agent          # add --action NAME=GROUP or --standby GROUP --approver secretd-approve-ha as needed
sudo -iu agent
tmux new -s night
cd ~/work && agent-secret run github-agent -- gh repo clone OWNER/REPO && cd REPO
claude --dangerously-skip-permissions "fix the failing tests on a branch and open a pull request"
```

Detach with `Ctrl-b d`. Each morning: `secretd log 50` (names only), `secretd close` if it is still open, then
review its pull requests. Start with a read-mostly task and one grant; widen the lease when the log matches what
the work needed.

### Good to know

- **A changed vault file is not served from memory.** If a group's file changes after `secret unlock` or
  `secretd open` (`secret set`, `unset`, `import`, `edit`, or `rotate-secret` saving), `secretd` refuses that group
  and logs it as stale: unlock or open again. `rotate-secret` likewise will not save over a group that changed
  since it read it.
- **`secretd open` refuses groups listed in `always-ask`**, as `secretd unlock` does.
- **`cred-backup add` keeps every version.** Each run writes to `files/<UTC time>/<full path>` in the image, so an
  earlier backup of the same path survives. Symlinks are followed (the target's content is stored), and the command
  exits 1 when nothing was stored.

### Rotation

`rotate-secret status` shows every registered credential; `rotate-secret ID` rotates one; a 09:00 job
(`rotate-secret remind`) sends a phone notification when something is due within 14 days. How it works:
[rotate-secret.md](rotate-secret.md).

### Before you change any credential file

`cred-backup add PATH` first: it copies the file into an encrypted disk image, so a mistake can be undone without
leaving a plain-text backup behind.

## Commands (`bin/`)

| Command | What it does |
|---|---|
| `secret` | The vault: `init`, `ls`, `set`, `unset`, `import`, `run GROUP -- cmd`, `unlock`, `lock`, `edit` |
| `secretd` | Holds unlocked groups in memory; serves leases to the `agent` user: `open`, `status`, `close`, `log` |
| `agent-secret` | The agent's side of a lease: `ls`, `run GROUP -- cmd`, `exec ACTION`, `request GROUP "why"` |
| `secretd-approve-ha` | Phone approval for standby groups through a Home Assistant notification |
| `agent-run` | Starts an agent without credential-like variables (aliases in `.bash_aliases`) |
| `git-secret-scan` | gitleaks before every commit and push (hooks configured in `.gitconfig`) |
| `agent-transcript-scrub` | Redacts secrets in agent transcripts; nightly launchd job |
| `rotate-secret` | Checks and rotates vault credentials and their copies ([rotate-secret.md](rotate-secret.md)) |
| `cred-backup` | Adds credential files to an encrypted disk image before they change |
| `agent-user-setup` | Creates and checks the `agent` user; its settings templates are in `agent/user/` |
| `agent-egress` | pf network allowlist for the `agent` user: `rules`, `install`, `status`, `off` |

## Documents

| Document | Contents |
|---|---|
| [strategy.md](strategy.md) | Why it is built this way: the rule, tiers, guardrails, the unattended design, alternatives, limits |
| [rotate-secret.md](rotate-secret.md) | How `rotate-secret` works: registry, providers, copies, the resumable rotation |
| [research.md](research.md) | What else existed in December 2026 for keeping credentials from agents, compared with this design |

## Local only (`private/`, never committed)

`docs/secrets/private/` is excluded by `.gitignore`. It holds machine-specific material: the action plan with the
remaining personal steps (start there), inventories, audits and an archive of working notes. Keep a copy in the
encrypted backup (`cred-backup add docs/secrets/private`).
