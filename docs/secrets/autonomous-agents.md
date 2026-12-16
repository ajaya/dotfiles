# Recommendation: running agents autonomously on a macOS workstation

Status: proposed 2026-12-15; the rollout is superseded by the action plan (`private/action-plan.md`, local only). Design detail: [strategy.md](strategy.md). What is exposed today:
`private/inventory-2026-12-15.md` (local only).

## The problem

Agents in yolo mode (Claude Code `--dangerously-skip-permissions`, Codex full-auto) run as your user. They can read
everything your user can: 984 files with plain-text credentials, the 16 secrets that `~/.bash_profile` exports into
every shell, 32 SSH keys and the cloud CLI tokens. When you are at the Mac you can approve each use with Touch ID.
In an autonomous session nobody is there to approve, so the controls must be set up before the session starts and
must not depend on the agent behaving well.

## Recommendation

1. **Run autonomous sessions as a separate macOS user, `agent`.** It can write only to the project folders it
   works on. macOS file permissions keep it out of your home folder. This removes most of today's exposure in one step,
   and no agent command can get around it.
2. **Give the agent its own credentials**, scoped to the job and expiring on their own: a GitHub fine-grained
   token for the listed repositories, GitLab project tokens, a Cloudflare token for one zone, staging-only app
   tokens. Never your own admin tokens.
3. **Approve in advance, per session.** Before you leave, open a lease with Touch ID: which named grants, for how
   long. A small broker (`secretd`) serves only what the lease allows and logs every use.
4. **Give actions, not secrets.** Where possible a grant is a reviewed script the broker runs with the secret
   (`agent-secret exec dns-read`). The agent gets the output, never the token, so it cannot copy or leak it.
5. **Out of band for anything else.** A request outside the lease goes to your phone (Home Assistant actionable
   notification, Face ID to answer). No answer means deny.
6. **Some credentials never go to an unattended agent:** Bitwarden, cloud root or owner accounts, production
   database admin, TLS/ACME and signing keys, the domain registrar, banking.

## Alternatives considered

| Option | Verdict |
|---|---|
| Encrypted bundle or disk image mounted at login | No. Once mounted, every process running as your user reads it, agents included. FileVault already covers disk theft. |
| Claude Code deny rules, sandbox and hooks only | Not enough alone. Deny rules match command text and can be bypassed with an indirect read; the docs call the sandbox "not a security boundary". Keep them as a second layer. |
| Give agents your own tokens and rotate often | No. A leaked token works until it is rotated, and it carries your full permissions. |
| A fresh VM or cloud sandbox per session | Strongest isolation, but slower to set up and harder for local work (Docker, local databases). Good later for long or risky runs; the `agent` user gets most of the benefit now. |

## Rollout

Each phase is useful on its own. Stop after any phase and you are better off than today.

| Phase | Work | Done when |
|---|---|---|
| 0. Stop the leaks (about 1 hour) | In the dotfiles repo, `.bash_profile` stops sourcing `~/.secrets`, shipped together with phase 1's `secret` command (see [strategy.md](strategy.md#working-through-the-dotfiles-repo)); drop `BW_SESSION`. Start agents with `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`; set Codex `shell_environment_policy` to exclude secrets. Delete `~/.secrets.bak-*`, `.bash_local.bak-*`, `~/.config.bak`, `~/.dotfiles-backup-*` (after you approve the list). | `env` in a new agent session shows no `*_TOKEN`, `*_KEY`, `*_SECRET`, `*_PASSWORD`. |
| 1. Interactive vault (half a day) | `age-plugin-se` key in the Secure Enclave plus a recovery key in Bitwarden; `~/.secrets.d/*.env` encrypted with sops; `~/bin/secret run`. Move `~/.secrets` in and delete it. | `secret run cloudflare -- …` asks for Touch ID; `~/.secrets` is gone. |
| 2. The `agent` user (half a day) | Create the user; a group with ACLs on the project folders it may change; its own `~/.claude` and Codex config with deny rules, sandbox and environment scrubbing. Move production `.env` files and keys out of those project folders first. | As `agent`: `cat your home folder/.ssh/id_ed25519` and `ls your home folder/.config` fail; a test task in a project folder succeeds. |
| 3. Agent credentials (1–2 hours) | GitHub fine-grained token, GitLab project tokens, Cloudflare zone token, staging tokens, an SSH key restricted on each server. All with expiry dates, listed in Bitwarden. | Each token works for its job and is refused for anything else (test one forbidden call each). |
| 4. Leases and broker (1–2 days) | `secretd` on a Unix socket: `lease open/show/close`, capability scripts in `~/.secrets.d/actions/`, raw grants for agent credentials, TTL, use counts, `audit.log`, kill switch. | A lease opened with Touch ID serves its grants to `agent` and refuses everything else; after the TTL it serves nothing. |
| 5. Phone approval (half a day) | `secret request` sends a Home Assistant actionable notification (unlock required, timeout = deny). | Allow adds the grant for 1 hour; ignoring it denies; both are in the audit log. |
| 6. Dry run | One overnight session with a small lease. | Next morning, the audit log matches what the session needed; nothing outside the lease was used. |

## Before and after an autonomous session

Before you leave:

1. Decide what the session may do; open a lease with only those grants and a TTL that ends before you are back.
2. Start the session as `agent`, from a clean environment.

When you are back:

1. `secretd log 50` and the Home Assistant notifications: what was used, when, by which command.
2. Close the lease if it is still open. Rotate any agent credential the session did not need but used.

## Limits

- The `agent` user can still read and change the project folders it is given. Keep production secrets out of them
  and review its commits before merging.
- A capability script is only as safe as its code. Keep the scripts short and reviewed; they run with the secret.
- An agent credential that is valid can be misused within its scope until it expires. Keep scopes narrow and
  expiry short.
- Home Assistant is part of the approval path. If it is down, requests time out and are denied, which is the safe
  side.

## Decisions for you

1. Approve phase 0 now (it changes how your shells get secrets: commands that expect `CF_API_TOKEN` and others in
   the environment will use `secret run` after phase 1).
2. The `agent` user, or a VM from the start?
3. Which jobs should autonomous sessions do in the first month? That decides the first grants and agent
   credentials.
