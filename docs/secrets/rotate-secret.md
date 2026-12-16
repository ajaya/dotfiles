# rotate-secret

`bin/rotate-secret` checks and rotates the credentials kept in the vault, and the copies of them that tools keep
elsewhere. Tests: `test/rotate-secret.sh` (a throwaway vault and a fake provider).

## When a rotation is done

1. A new value exists and works.
2. Every place that holds the credential holds the new value, and each of those places works.
3. The old value no longer works.
4. Nothing but the vault ever held either value on disk.
5. It is recorded, so the next rotation happens on time without anyone remembering.

## Commands

```text
rotate-secret status [--cached]   every registered credential: valid, expires, last rotated, due, copies, reason
rotate-secret ID                  rotate one: [r]otate, [p]aste a value you already have, [s]kip, [q]uit
rotate-secret due                 rotate everything due within 14 days, one at a time
rotate-secret resume ID           finish a rotation that stopped part way
rotate-secret abort ID            drop an unfinished new value (only before it replaced the old one)
rotate-secret adopt [--write]     registry entries for vault names that have none
rotate-secret remind [--dry-run]  phone notification (Home Assistant) when something is due; run by the 09:00 job
```

`status` shows `valid`, `INVALID` (the provider rejected the value) or `?` (no answer, for example offline) with
the reason; only `INVALID` counts as broken.

## The registry: what each credential is, never its value

`~/.config/rotate-secret/credentials.toml`; records of past rotations in `state.json` beside it.

```toml
[gitlab-work]
vault        = "work/GITLAB_TOKEN"            # group/NAME in ~/.secrets.d
provider     = "gitlab"
host         = "git.example.com"
rotate_every = "90d"                           # the provider's own expiry is used when it has one
copies       = ["glab:git.example.com", "docker:registry.example.com"]
```

Adding a credential is a registry entry, not code. Name it as in
[the naming rule](README.md#naming-the-dashboard-tells-you-where-a-token-lives).

## Providers

Each provider can `check` a value (works? expiry? identity?), `create` a new one (through the API where the
provider allows it, otherwise it opens the page and reads your paste) and `revoke` the old one (or checks that it
stopped working).

| Provider | Notes |
|---|---|
| `github` | Token expiry from the API; revoke through the credential-revoke API |
| `gitlab` | Self-rotate and revoke through the API |
| `cloudflare-token` | User and account tokens (`tokens/verify` per account); roll through the API |
| `cloudflare-key` | Global API key (retire it; use scoped tokens) |
| `openai`, `anthropic`, `atlassian`, `oracle` | Checked through their APIs; new values are pasted |
| `manual` | Anything else: you are guided and confirm each step |

## Copies

A copy is `type:target` in the registry: `glab:HOST`, `gh:HOST`, `docker:REGISTRY`, `file:PATH` and `manual:TEXT`
(a checklist line you confirm). Each is written from stdin and then checked. Planned: `keychain:`, `ssh:HOST:PATH`,
`github-actions:OWNER/REPO:NAME` and `rotate-secret where` to find copies the registry is missing.

## A rotation is a resumable transaction in the vault

1. Check the old value.
2. Create the new one and store it at once as `NAME__NEXT` in the vault (encrypted).
3. Check the new value.
4. Swap: `NAME` becomes the new value; the old one is kept as `NAME__PREV`.
5. Write each copy, then check it.
6. Revoke the old value; checking it must now fail.
7. Delete `NAME__PREV`; record the date and the expiry.

If anything stops it, `rotate-secret resume ID` continues from the recorded step. Values are never printed, passed
as arguments or written outside the vault. Each run decrypts a group once (one Touch ID), or not at all when it is
unlocked.

## Not in scope

- A credential server (Vault, Infisical): one workstation does not need one; see the [research](research.md).
- Short-lived tokens that need no rotation (OIDC, GitHub App tokens): mark them `rotate_every = "never"`.
