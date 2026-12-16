# rotate-secret: honest checks, safe copies, tool-held credentials — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `rotate-secret status` trustworthy (INVALID only on a definite rejection, with the reason shown), make every copy fail closed and never write plaintext on this Mac, add `ssh:` and `github-actions:` copies, and bring credentials that today live only inside tools (glab, gh, Docker) into the vault with `adopt --from`.

**Architecture:** All in `bin/rotate-secret`. `Provider.check` returns a `Check(result, expires, reason)`; status gets a REASON column. Copies validate their spec at registry load (`Copy.validate()`), before any rotation starts, and `Rotation` accepts a copy only when `check(new) is True` (manual copies: your confirmation). `adopt --from KIND` reads values from tools into the vault through `Vault.save` and registers the tool as a copy.

**Tech Stack:** Python 3.9+ standard library, one file; bash tests with `ssh`/`gh` shims on `PATH`.

**Spec:** `docs/secrets/rotate-secret-redesign.md` ("3. Copies", "4. Rotation", "6. Commands"); Codex plan review of 2026-12-15 (findings folded in below); user report: `status` showed 7 INVALID, several of them wrong.

## Global Constraints

- Values never in argv, on screen, or on this Mac's disk outside the vault. Test fixtures may use `file:` copies only when `ROTATE_SECRET_TEST=1`.
- Python 3.9 compatible; `test/rotate-secret.sh` passes under `/usr/bin/python3` and the mise Python.
- A copy that is not verified (`check(new) is not True`, manual copy not confirmed) stops the rotation at the copies step; `NAME__PREV` stays in the vault until every copy is verified.
- Spec form for ssh, verbatim: `ssh:HOST:PATH` ("write over ssh stdin, mode 600"). The env-file `VAR` form is out of scope (Codex: cut).
- Repo checks (AGENTS.md): shellcheck, `py_compile`, cspell 0 issues, every `test/*.sh` passes. Tests never pass a value to `grep` or any other argv: compare with `cmp`/files or `[[ ]]`.

## Review Focus

1. Service unreachable / network down → CHECK `?` with reason `unreachable`, never INVALID, never DUE.
2. A copy spec that is malformed or option-like (`ssh:-oProxyCommand=x:/p`, `github-actions:../x:Y`, `ssh:host:` with no path) → refused when the registry loads, before any value is created.
3. Remote write interrupted or destination a symlink → remote file unchanged, temp file removed, copy reported FAILED.
4. `adopt --from docker` when Docker has no credential store → imports the value into the vault and says plainly that Docker still holds it in plain text, with the `credsStore` fix; never writes Docker config itself.
5. `adopt --from` run twice → no duplicate registry entries, no second vault write when the vault already holds the same value.

---

### Task 1: Checks that say why, and INVALID only when certain

**Files:**
- Modify: `bin/rotate-secret` (`Check` namedtuple; every `Provider.check`; `Rotation` and `status` callers; status REASON column)
- Test: `test/rotate-secret.sh`

**Interfaces:**
- Produces: `Check = namedtuple("Check", "result expires reason")`, `result` in `VALID|INVALID|UNKNOWN`, `reason` a short string with no value in it (`"200"`, `"401 rejected"`, `"ORA-01017"`, `"unreachable"`, `"not checkable"`). All providers return `Check`. `http()` keeps returning `(code, headers, json)`; code 0 means unreachable.

- [ ] **Step 1: Write the failing test** — fake provider honours `ROTATE_SECRET_FAKE_DOWN=1` by returning `Check(UNKNOWN, None, "unreachable")`; assert `status` row for `svc` has `?`, contains `unreachable`, and is not `DUE`. Assert the header line contains `REASON`.
- [ ] **Step 2: Run** `test/rotate-secret.sh` — Expected: FAIL (no REASON column)
- [ ] **Step 3: Implement.** Classification rules, per provider:
  - GitHub: 200 VALID; 401 INVALID; 403/429/other UNKNOWN (rate limit, SSO).
  - GitLab: 200 active VALID; 401 INVALID; 200 with `revoked` or `active: false` INVALID ("revoked"/"inactive"); else UNKNOWN.
  - Cloudflare token: `/user/tokens/verify` active → VALID. Otherwise `GET /accounts` with the token; for each account id `GET /accounts/{id}/tokens/verify`; active → VALID and remember `(account_id, token_id)` so `create` rolls with `PUT /accounts/{id}/tokens/{tid}/value`. INVALID only when the user verify said 401/400 code 1000 *and* no account verify succeeded.
  - Cloudflare key: 200 success VALID; 400/403 with errors codes 6003/9103/10000 INVALID; else UNKNOWN; missing email → UNKNOWN "no email".
  - OpenAI/Anthropic: 200 VALID; 401 INVALID; else UNKNOWN.
  - Atlassian/manual: as now, with reasons.
- [ ] **Step 4: Run** both Pythons — Expected: `rotate-secret: all checks passed`
- [ ] **Step 5: Commit** `fix(rotate-secret): checks report why and mark INVALID only on a rejection`

### Task 2: Copies fail closed, are validated up front, and never write plaintext here

**Files:**
- Modify: `bin/rotate-secret` (`Copy.validate()`, `load_registry` calls it, `Rotation.resume` copies step, `FileCopy` test-only, `DockerCopy.write` refuses without a credential store, `run_raw`)
- Test: `test/rotate-secret.sh`

**Interfaces:**
- Produces: `Copy.validate(self) -> None` (raises `Stop` naming the spec's *type and position*, never the whole spec text beyond the type); `run_raw(argv, stdin: bytes|None) -> (int, bytes)` without stripping; `make_copy` unchanged signature. Copies step: accepted only if `cp.write(new)` and `cp.check(new) is True`; `Copy` (manual) `check` returns True only after your confirmation in `write`.
- Validation rules: host `^[A-Za-z0-9][A-Za-z0-9.-]*$` (optionally `user@` prefix with `^[a-z_][a-z0-9_-]*$`); ssh path absolute or `~/`-relative, no `..` components, no NUL/newline; repo `^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$`; Actions secret name `^[A-Z_][A-Z0-9_]*$`; docker registry `^[A-Za-z0-9.-]+(:\d+)?$` with optional `:USER` after it (parse with `rsplit` so ports work); `file:` only when `TEST`.

- [ ] **Step 1: Write the failing tests** — registry entry with `copies = ["ssh:-oProxyCommand=x:/tmp/p"]` → `"$rs" --yes svcbad` exits 1 with `invalid copy`, and the fake provider's valid list is unchanged (no value created). A copy whose `check` returns None (test shim `ssh` whose `cat` fails after a good write) → rotation stops, `ZZ_SVC_TOKEN__PREV` still in the vault.
- [ ] **Step 2: Run** — Expected: FAIL
- [ ] **Step 3: Implement** validation at `load_registry`, fail-closed copies step, `DockerCopy.write` returns False with "Docker has no credential store: set credsStore to osxkeychain first" when `current()` came from inline `auths`, `FileCopy` refused outside tests.
- [ ] **Step 4: Run** both Pythons — Expected: passed
- [ ] **Step 5: Commit** `fix(rotate-secret): copies are validated first, verified strictly, never plaintext`

### Task 3: `ssh:HOST:PATH` copy

**Files:** Modify `bin/rotate-secret` (`SshCopy`, `COPIES["ssh"]`); Test `test/rotate-secret.sh`

**Interfaces:**
- Consumes: `run_raw`, `Copy.validate`.
- Produces: `SshCopy(spec)`; `holds` → `ssh -T -o BatchMode=yes HOST -- cat -- PATH` (shell-quoted) equals value (bytes, trailing single newline ignored), None on failure; `check(v)` is `holds(v) is True`; `write` runs one remote script on stdin-fed value:

```sh
set -e; p=PATH; d=$(dirname -- "$p")
[ -d "$p" ] && exit 3; [ -L "$p" ] && exit 4
t=$(mktemp "$d/.rotate-secret.XXXXXX"); trap 'rm -f -- "$t"' EXIT
chmod 600 -- "$t"; cat > "$t"; mv -f -- "$t" "$p"; trap - EXIT
```

- [ ] **Step 1: Write the failing test** — shim `$tmp/shim/ssh` that skips `-T`, `-o X`, takes the host, skips `--`, fails 255 for host `down.invalid`, else `exec sh -c "$*"` on the rest; it also appends its argv to `$tmp/ssh-argv`. `[svc2]` copies `["ssh:nas.invalid:$tmp/remote-token"]`. Assert after rotation: `cmp` of `$tmp/remote-token` with the vault value (via `secret run ... printf > $tmp/expect`); mode `600`; `$tmp/ssh-argv` does not contain the value (`grep -F -f $tmp/expect` must fail, value read from file, not argv); a symlink at the destination → FAILED, link target untouched; host `down.invalid` → stops with `rotate-secret resume svc3`.
- [ ] **Step 2: Run** — Expected: FAIL `unknown copy type`
- [ ] **Step 3: Implement** `SshCopy`
- [ ] **Step 4: Run** both Pythons — Expected: passed
- [ ] **Step 5: Commit** `feat(rotate-secret): ssh copies, written atomically with mode 600`

### Task 4: `github-actions:OWNER/REPO:NAME` copy

**Files:** Modify `bin/rotate-secret` (`GithubActionsCopy`); Test `test/rotate-secret.sh`

**Interfaces:**
- Produces: `GithubActionsCopy(spec)`; `holds` None; `write` records `self.started = now()` then `gh secret set NAME --repo REPO` with the value on stdin; `check` True only when `gh secret list --repo REPO --json name,updatedAt` parses, lists NAME, and `updatedAt >= self.started - 5s`; False otherwise (including malformed JSON or a failed list).

- [ ] **Step 1: Write the failing test** — shim `gh`: `secret set` stores stdin in `$tmp/gh-NAME`, `secret list` prints JSON with `updatedAt` = now for stored names (or `{}` garbage when `GH_SHIM_GARBAGE=1`), repo `bad/repo` exits 1. Assert: stored file equals the vault value (`cmp`); garbage list → rotation stops; `bad/repo` → stops with resume hint.
- [ ] **Step 2: Run** — Expected: FAIL
- [ ] **Step 3: Implement**
- [ ] **Step 4: Run** both Pythons — Expected: passed
- [ ] **Step 5: Commit** `feat(rotate-secret): GitHub Actions secret copies through gh`

### Task 5: `adopt --from glab|gh|docker` and `where ID`

**Files:**
- Modify: `bin/rotate-secret` (`tool_candidates() -> list[str]`, `adopt_from(kind, reg, vault, write)`, `where(cid, conf, vault)`, `main`, docstring); `README.md` rotation paragraph; `docs/secrets/rotate-secret-redesign.md` status line; `cspell.json` if needed
- Test: `test/rotate-secret.sh`

**Interfaces:**
- Consumes: `GlabCopy`, `GhCopy`, `DockerCopy` (each gets `read() -> str|None`, the tool's current value), `Vault.save`, `load_registry`.
- Produces:
  - `tool_candidates()` → `glab:HOST` for each host under `hosts:` in `${GLAB_CONFIG_DIR:-~/.config/glab-cli}/config.yml` (line scan, four-space keys), `gh:HOST` from `gh auth status --json hosts` or `github.com`, `docker:REGISTRY` from `auths` keys and `docker-credential-<credsStore> list`.
  - `adopt --from KIND [--write]`: for each candidate of that kind with a readable value: if a registered entry's vault value equals it → add the copy to that entry; else propose entry `[KIND-HOST]` with `vault = "tools/<NAME>"` (`GLAB_<HOST>_TOKEN`, `GH_<HOST>_TOKEN`, `DOCKER_<REGISTRY>_PASSWORD`, non-identifier characters → `_`, upper-case), provider `gitlab` (host) / `github` / `manual`, `copies = ["KIND:TARGET"]`. With `--write`: store the value in vault group `tools` (one decrypt, one save), append the entries. Docker inline auth → also print the plaintext warning (Review Focus 4).
  - `where ID` → candidates whose `holds(current value)` is True and which the entry does not already list (compare normalized: kind + target before any `:USER`); prints valid TOML `copies = [ ... ]` for the entry and a count.

- [ ] **Step 1: Write the failing tests** — `HOME=$tmp/home` with `.docker/config.json` inline `auths` for `reg.example` holding the current `svc` value and `other.example` holding `nope`: `where svc` lists `docker:reg.example`, not `other.example`, and its output does not contain the value (`grep -F -f` on a value file must fail). `adopt --from docker --write` twice → one `[docker-other-example]` entry, `tools/DOCKER_OTHER_EXAMPLE_PASSWORD` in the vault equals `nope`, `svc` gains `docker:reg.example`, and the output mentions `credsStore`.
- [ ] **Step 2: Run** — Expected: FAIL `unknown command`
- [ ] **Step 3: Implement**
- [ ] **Step 4: Run all repo checks** — `shellcheck test/*.sh && python3 -m py_compile bin/rotate-secret && npx --yes cspell --no-progress --gitignore --dot "**/*" && for t in test/*.sh; do $t | tail -1; done` — Expected: silent shellcheck, `Issues found: 0`, every test passed
- [ ] **Step 5: Commit** `feat(rotate-secret): adopt tool-held credentials and find unregistered copies`

## Not in this plan

Project credentials (the EBA app tokens and its Oracle passwords) belong to their project, not the personal vault; they leave the registry and the daily unlock, and Oracle provider changes are dropped. SSH keys, cloud CLI profiles (`~/.azure`, `~/.aws`, gcloud), Kamal secrets and project `.env` files: each needs its own provider (key generation and authorized_keys distribution, cloud IAM key rotation, per-project deploy). The inventory lists them; they get a plan once these copy types exist.
