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

### An agent in your session (attended)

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
    swap --> copies["5 update copies:<br/>keychain, Docker, glab, files"]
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

### Before you change any credential file

`cred-backup add PATH` first: it copies the file into an encrypted disk image, so a mistake can be undone without
leaving a plain-text backup behind.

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
