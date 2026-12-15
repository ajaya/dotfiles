# rotate-secret: review and redesign

Status 2026-12-15: **built** as `bin/rotate-secret` (tests: `test/rotate-secret.sh`). Not yet built: `where`
(search for copies), `ssh:` and `github-actions:` copies. The old tool is `private/rotate-secret.legacy` (local only; was `~/.local/bin/rotate-secret`,
written 2026-12-02). It no longer runs: it reads and writes `~/.secrets`, which the vault replaced.

## Review of the current tool

**Keep these ideas.** They are right and most tools get them wrong:

- Values never on the command line or the screen: HTTP auth goes to `curl -K -` on stdin, pasted values are
  read silently, `sqlplus` gets its connect string on stdin.
- Validate before and after: check the old value, validate the new one, store it, read it back, validate again.
- Rotate through the provider's API where one exists: GitLab self-rotate, Cloudflare roll, restic key add/remove,
  Oracle `ALTER USER`.
- Overlap, then revoke (restic): add the new key, switch over, remove the old key last.
- Copies follow (glab): any glab host holding the old token gets the new one.

**Problems**, from the root down:

| # | Problem | Effect |
|---|---|---|
| 1 | The store is hard-coded: `cur()` *sources* `~/.secrets` (runs it as shell) and `set_secret` edits it with awk | Broke with the vault switch; a crafted line in the file would run code |
| 2 | Every update wrote a plaintext `~/.secrets.bak-*`; a failed validation wrote a plaintext `.pending-*` | This is where the 9 `.secrets.bak` files deleted on 2026-12-15 came from: rotation multiplied the secret on disk |
| 3 | What a credential *is* lives in code: a `case` on variable names, plus sites, account files and the Oracle URL inline | Adding a credential means editing the script; personal details sit in a tool |
| 4 | It knows one copy (glab) of each credential. The others are invisible: Docker registry logins, `gh` keyring, NAS and server configs, CI secrets, Home Assistant | A rotation leaves stale copies that break, or old values that keep working |
| 5 | No record: not when a credential was created, when it expires, when it was last rotated, or what scopes it has | Rotation only happens when you remember; expiry surprises you |
| 6 | Auto-rotation revokes the old value at the provider *before* the new one is stored | A crash between the two loses the only working value (the plaintext `.pending` file was the patch) |
| 7 | Revoking the old value is a reminder for most providers | Old values stay valid indefinitely |
| 8 | 417 lines of bash for structured work (JSON, state, retries) | Hard to test; there are no tests |

## First principles

A credential rotation is complete when, and only when:

1. a new value exists and works;
2. every place that holds the credential holds the new value, and each of those places works;
3. the old value no longer works;
4. nothing but the vault ever held either value on disk;
5. it is recorded, so the next rotation happens on time without anyone remembering.

The old tool does 1, half of 2, half of 3, and fails 4 and 5. The design below makes all five the definition of
done, and makes the routine case a single command.

## Design

### 1. A registry: what each credential is (no values)

`config/credentials.toml`, version-controlled, holds no secrets:

```toml
[openai]                      # id
vault      = "openai/OPENAI_API_KEY"   # group/NAME in ~/.secrets.d
provider   = "openai"
rotate_every = "180d"
note       = "personal project key"

[gitlab-work]
vault      = "work/GITLAB_TOKEN"
provider   = "gitlab"
host       = "git.example.com"
rotate_every = "90d"          # provider expiry is read from the API when it has one
copies     = ["glab:git.example.com", "docker:registry.example.com"]

[ghcr]
vault      = "github/CR_PAT"
provider   = "github"
copies     = ["docker:ghcr.io"]
```

Adding a credential is a few lines here, not code. `rotate-secret adopt` proposes entries for vault names that
have none (provider guessed from the name, as `kind()` does now).

### 2. Providers: one small module each, four operations

| Operation | Purpose | Examples |
|---|---|---|
| `check(value)` | Works? Plus expiry and identity when the API says | GitHub `/user` + token-expiry header, GitLab `personal_access_tokens/self`, Cloudflare `tokens/verify` |
| `create(old)` | New value, keeping the old one alive when the provider allows | GitLab self-rotate, Cloudflare roll, restic `key add`, Oracle `ALTER USER`; otherwise *guided*: open the page, read the paste |
| `revoke(old)` | Make the old value stop working | GitHub credential-revoke API, restic `key remove`, GitLab revoke by id; otherwise guided plus a `check(old)` that must fail |
| `expires(value)` | Date, if the provider has one | GitHub, GitLab, Cloudflare |

Today's validators and rotators move into these modules unchanged in behaviour. Personal details (sites, hosts,
account files) move to the registry.

### 3. Copies: sinks that can be read, written and checked

A copy is `type:target`. Each sink type can `holds(value)`, `write(value)` and `check()`:

- `glab:HOST` (exists today), `gh:HOST` (keyring), `docker:REGISTRY` (`docker login --password-stdin`)
- `ssh:HOST:PATH` for a token in a file on the NAS or a server (write over ssh stdin, mode 600)
- `github-actions:OWNER/REPO:NAME` (`gh secret set`, value on stdin)
- `manual:TEXT` for anything else: shown as a checklist line, and you confirm it

`rotate-secret where NAME` scans the known sink types for the current value (hash comparison, never printed)
and suggests copies the registry is missing. Run once at adoption, it builds the copy lists.

### 4. Rotation as a resumable transaction in the vault

The vault is the only place a value is ever written, and every step is recorded there, encrypted:

1. `check` the old value.
2. `create` the new one; store it immediately as `NAME__NEXT` in the vault (encrypted; replaces `.pending`).
3. `check` the new value.
4. Swap in the vault: `NAME` becomes the new value, the old one is kept as `NAME__PREV` (replaces `.bak`).
5. Write each copy, then `check` each copy.
6. `revoke` the old value; `check(old)` must now fail.
7. Delete `NAME__PREV`; record `rotated_at` and `expires_at` in the registry's state file.

If anything stops it, `rotate-secret resume NAME` continues from the recorded step; nothing is ever on disk in
plaintext. Each run decrypts a group once (one Touch ID), not once per lookup.

### 5. Status and reminders: rotation happens without remembering

- `rotate-secret status`: every credential, valid or not, expiry, age, copies in sync, due or not.
- The nightly job (next to the transcript scrub) runs `status --quiet`. If something expires or falls due
  within 14 days, it sends one Home Assistant notification, the same channel as agent approvals.
- `rotate-secret due` rotates everything due, one at a time, same choices as now (`rotate`, `paste`, `skip`).

`status` needs every value, so a nightly run cannot use Touch ID. Option: a run with the values of unlocked
groups only, plus expiry dates stored at the last rotation (no decryption needed for those).

### 6. Commands

```
rotate-secret status                 table: valid, expires, age, copies, due
rotate-secret NAME                   rotate one (choices: rotate, paste, skip, quit)
rotate-secret due                    rotate everything due
rotate-secret resume NAME            continue an interrupted rotation
rotate-secret where NAME             find copies of the current value
rotate-secret adopt                  registry entries for vault names that have none
```

Python, in dotfiles `bin/` with tests that use a throwaway vault and fake providers (like `test/secretd.sh`),
linked into `~/.local/bin` by the dotfiles installer.

## What changes for you

| Today | After |
|---|---|
| Remember to rotate; find each copy yourself | A phone reminder 14 days before expiry; copies listed and updated |
| Plaintext backup and pending files per rotation | Nothing outside the vault |
| Crash mid-rotation can lose the only working value | `resume` continues from the recorded step |
| New credential = edit the script | New credential = a registry entry, or `adopt` |

## Not in scope

- A credential server (Vault, Infisical): one laptop does not need one; the research report covers it.
- Short-lived tokens that need no rotation (OIDC, GitHub App tokens): worth it per provider later. The registry
  can mark such a credential `rotate_every = "never"`.

## Found while reviewing

- `~/.docker/config.json` has **no credential store**: 7 registry logins are stored inline (base64, i.e. plain
  text), including `ghcr.io` (probably `CR_PAT`) and the work registries. Fix: set
  `"credsStore": "osxkeychain"` and log in again to each registry (then the inline entries can go).
  This is the first `docker:` copy the redesign has to handle.
