# Why it is built this way

The design behind the [secrets tools](README.md). Goal: an AI agent cannot use a credential unless you approved
it, at that moment when you are at the Mac, or in advance, for that session and purpose only, when agents run
alone.

## The rule that decides everything

**Anything your macOS account can read without a prompt, every agent can read.** Agents run as you. Hiding a
file, renaming it, or keeping it in an encrypted bundle that mounts at login does not change that: once mounted,
it is an ordinary folder. FileVault already encrypts the disk at rest.

So: **no usable credential sits in a readable file or in the shell environment.** Each one lives in a store that
asks you (Touch ID or a dialog) when it is used, and is handed only to the one command that needs it.

## Where credentials leak on a typical workstation

1. **A sourced secrets file** (`~/.secrets` from `.bash_profile`): every program, every agent, inherits every
   token, and some agents snapshot their environment to disk. The largest leak; the vault replaces it.
2. **Exported session keys** (`BW_SESSION`): with a live value, any process can read the password manager.
3. **Agent transcripts** keep what the agent saw, tokens included.
4. **Backups and copies**: old `.bak` files, installer backups, a copied `~/.config`.
5. **SSH private keys** in `~/.ssh`, readable by every process.
6. **Tool credential files**: cloud CLIs, Docker's `config.json` without a credential store, `glab`, Kamal.
7. **Project `.env` files** with real values.

## Three tiers

| Tier | What | Where it lives | Approval |
|---|---|---|---|
| 1. Crown jewels | Cloud and DNS admin, production databases, TLS and signing keys, the password manager | The vault: sops + age, the key in the Secure Enclave (`age-plugin-se`) | Touch ID per use, or once a day for groups you choose |
| 2. SSH | SSH keys | A password manager's SSH agent; key files deleted | Per use or per session |
| 3. Daily tooling | `gh`, `glab`, Docker logins with narrow tokens; local `.env` with test values only | The tool's own keychain storage | None: scope them so the worst case is small |

Why sops + age with the Secure Enclave: decryption happens per command, not at login; the encrypted files can be
synced and backed up safely; the key cannot be copied, even by a process with full file access. A second, offline
recovery recipient restores the vault on a new machine.

Cloud CLIs that keep their own token files: prefer short-lived logins (AWS SSO or `aws-vault`, `az login`,
`gcloud auth login`), move service-account keys into tier 1, point Kamal's secrets at `secret run`, and set
Docker's `credsStore` to `osxkeychain`.

## Agent guardrails: a second layer, not the main control

Claude Code (documentation checked December 2026):

- **Deny rules hold in every mode**, bypass included, but `Read(...)` rules stop the file tools and recognised
  commands, not every indirect read (a script that opens the file).
- **The sandbox** hides `~/.ssh` and `~/.aws` from sandboxed commands; set `allowUnsandboxedCommands: false`. The
  documentation calls it "not a security boundary".
- **`CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`** strips credential-like variables from subprocesses.
- **Hooks** run before permission rules but fail open on timeout.

Codex: `shell_environment_policy` so it does not inherit `*_TOKEN`, `*_KEY`, `*_SECRET`, `*_PASSWORD`.

These help, but the tiers are what hold: a rule can be misconfigured or worked around; a Touch ID prompt cannot be
clicked by an agent.

## Unattended agents

Touch ID only works when you are at the Mac. For agents that run alone, approval moves **before** the session (a
lease) or **out of band** (your phone), and the agent gets **actions, not secrets** wherever possible.

1. **A separate macOS user, `agent`.** It works on its own clones and pushes branches you review. File permissions
   keep it out of your home folder, whatever command it runs; this removes most exposure in one step.
2. **Its own credentials**, made for the job and expiring on their own: a GitHub fine-grained token for listed
   repositories (contents and pull requests only), GitLab project tokens, a Cloudflare token for one zone, staging
   tokens, an SSH key with `restrict` and a forced command. Never your own admin tokens.
3. **A broker it can ask but not read** (`secretd`). It holds nothing until you open a lease with a time limit and
   named grants; peer credentials from the kernel decide who is asking. Actions are reviewed scripts the broker
   runs with the secret; the agent sees only their output. Raw values go only to `*-agent` groups. Every request
   is logged, names only.
4. **Your phone for anything else.** A standby group needs a tap on a Home Assistant notification; no answer
   means no. A yes grants that group for one hour.
5. **Never grantable while you are away:** the password manager, cloud root or owner accounts, production
   database admin, TLS and signing keys, the domain registrar, banking (`never-grant`).
6. **Network allowlist** for the `agent` user (`agent-egress`), so a leaked token cannot be sent anywhere unlisted.

| | You at the Mac | Agents alone |
|---|---|---|
| Runs as | Your user | The `agent` user |
| Reads your home folder | Yes, so nothing there may be plain text | No |
| Crown jewels | `secret run`, Touch ID | Only actions inside an open lease |
| Credentials | Your own | Agent credentials, scoped and expiring |
| Anything else | Approve on the spot | Phone notification; no answer means no |
| Record | Shell history | `audit.log` |

## Alternatives considered

| Option | Verdict |
|---|---|
| Encrypted bundle or disk image mounted at login | No: once mounted, every process running as you reads it |
| Deny rules, sandbox and hooks only | Not enough alone; kept as the second layer |
| Agents use your own tokens, rotated often | No: a leaked token carries your full rights until rotated |
| A fresh VM or cloud sandbox per session | Strongest; slower to set up and harder for local work. Good later for long or risky runs |
| An HTTP credential proxy (OneCLI and others) | Worth adding if agents need many web-API tokens; see the [research](research.md) |

## Limits

- The `agent` user can change the clones it is given: review its commits before merging.
- An action script is only as safe as its code: keep them short and reviewed.
- A valid agent credential can be misused within its scope until it expires: keep scopes narrow, expiry short.
- Home Assistant is part of the approval path; if it is down, requests time out and are refused.
