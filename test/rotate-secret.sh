#!/usr/bin/env bash
# bin/rotate-secret against a throwaway vault (plain age key) and a fake provider whose valid values live in a
# file, with a file copy. Covers: adopt, status, a full rotation, a new value that fails, resume after a stop,
# abort, and that no value lands on disk outside the vault.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
secret="$repo_root/bin/secret"
rs="$repo_root/bin/rotate-secret"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

export SECRETS_DIR="$tmp/vault" ROTATE_SECRET_DIR="$tmp/conf" ROTATE_SECRET_TEST=1 ROTATE_SECRET_FAKE="$tmp/valid"
export SECRETD_UNLOCK_SOCKET="$tmp/none.sock"   # never pick up a real unlocked group
age-keygen -o "$tmp/recovery.txt" 2>/dev/null
"$secret" init --plain --recovery "$(age-keygen -y "$tmp/recovery.txt")" >/dev/null
printf 'old-1' | "$secret" set svc ZZ_SVC_TOKEN
printf 'me@example.invalid' | "$secret" set svc ZZ_SVC_EMAIL
echo old-1 >"$tmp/valid"
echo old-1 >"$tmp/copy"

val() { "$secret" run svc -- sh -c "printf %s \"\${$1:-}\""; }

# adopt proposes the token, not the e-mail
out="$("$rs" adopt)"
grep -q 'vault = "svc/ZZ_SVC_TOKEN"' <<<"$out" || fail "adopt missed the token"
grep -q 'ZZ_SVC_EMAIL' <<<"$out" && fail "adopt proposed a non-secret"

mkdir -p "$tmp/conf"
cat >"$tmp/conf/credentials.toml" <<EOF
[svc]
vault = "svc/ZZ_SVC_TOKEN"
provider = "fake"
rotate_every = "30d"
copies = ["file:$tmp/copy"]
EOF

# the registry reader without tomllib (Python < 3.11) handles comments, also after values and inside strings
python3 - "$rs" <<'PY' || fail "fallback registry reader"
import builtins, importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("rs", sys.argv[1])
spec = importlib.util.spec_from_loader("rs", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
real = builtins.__import__
def no_tomllib(name, *a, **k):
    if name == "tomllib":
        raise ModuleNotFoundError(name)
    return real(name, *a, **k)
builtins.__import__ = no_tomllib
d = m.load_toml('# top\n[a]\nvault = "g/N"   # note\ncopies = ["docker:x"]  # tail\nnote = "has # inside"\nn = 3\n')
assert d == {"a": {"vault": "g/N", "copies": ["docker:x"], "note": "has # inside", "n": 3}}, d
PY

# status: valid, never rotated, copy in sync
st="$("$rs" status)"
grep -E '^svc +svc/ZZ_SVC_TOKEN +valid +- +never .* 1/1' <<<"$st" >/dev/null || fail "status: $st"

grep -q REASON <<<"$st" || fail "status has no REASON column"

# service unreachable: unknown with the reason, never INVALID or DUE, and remind stays quiet
st="$(ROTATE_SECRET_FAKE_DOWN=1 "$rs" status)"
grep -E '^svc +svc/ZZ_SVC_TOKEN +\? ' <<<"$st" >/dev/null || fail "unreachable not shown as ?: $st"
grep -q unreachable <<<"$st" || fail "no reason for an unreachable service: $st"
grep -Eq '^svc .* DUE( |$)' <<<"$st" && fail "unreachable marked DUE: $st"
[[ -z "$("$rs" remind --dry-run)" ]] || fail "remind reported an unreachable service"

# full rotation
"$rs" --yes svc 2>/dev/null || fail "rotation failed"
new="$(val ZZ_SVC_TOKEN)"
[[ "$new" == fake-* ]] || fail "vault not updated"
[[ "$(cat "$tmp/copy")" == "$new" ]] || fail "copy not updated"
grep -qx old-1 "$tmp/valid" && fail "old value not revoked"
[[ -z "$(val ZZ_SVC_TOKEN__NEXT)$(val ZZ_SVC_TOKEN__PREV)" ]] || fail "leftover NEXT/PREV in the vault"
python3 -c "import json,sys; r=json.load(open('$tmp/conf/state.json'))['svc']; sys.exit(0 if r.get('rotated_at') and 'step' not in r else 1)" \
  || fail "rotation not recorded"

# a new value that does not work: kept as __NEXT, vault value unchanged, abort drops it
ROTATE_SECRET_FAKE_BROKEN=1 "$rs" --yes svc 2>/dev/null && fail "broken new value accepted"
[[ "$(val ZZ_SVC_TOKEN)" == "$new" ]] || fail "vault changed after a failed check"
[[ -n "$(val ZZ_SVC_TOKEN__NEXT)" ]] || fail "failed value not kept as __NEXT"
"$rs" --yes svc 2>/dev/null && fail "started a new rotation over an unfinished one"
"$rs" --yes abort svc 2>/dev/null || fail "abort failed"
[[ -z "$(val ZZ_SVC_TOKEN__NEXT)" ]] || fail "abort left __NEXT"

# stop after the swap, then resume to the end
ROTATE_SECRET_FAIL_AT=copies "$rs" --yes svc 2>/dev/null && fail "test stop did not stop"
grep -q UNFINISHED <<<"$("$rs" status)" || fail "status does not show the unfinished rotation"
newer="$(val ZZ_SVC_TOKEN)"
[[ "$newer" != "$new" && -n "$(val ZZ_SVC_TOKEN__PREV)" ]] || fail "not swapped before the stop"
"$rs" --yes resume svc 2>/dev/null || fail "resume failed"
[[ -z "$(val ZZ_SVC_TOKEN__PREV)" ]] || fail "resume left __PREV"
grep -qx "$new" "$tmp/valid" && fail "resume did not revoke the previous value"

# due and remind use the records
ROTATE_SECRET_FAKE_EXPIRES="$(date -u -v+3d +%Y-%m-%d 2>/dev/null || date -u -d +3days +%Y-%m-%d)" "$rs" status >/dev/null
grep -q 'svc' <<<"$("$rs" remind --dry-run)" || fail "remind did not report an expiry in 3 days"

# no value outside the vault (state, registry, config dir)
for v in old-1 "$new" "$newer"; do grep -rq -- "$v" "$tmp/conf" && fail "a value is stored in the config folder"; done

# group names: whatever bin/secret accepts works, path tricks do not
python3 - "$rs" <<'PY' || fail "group name validation differs from bin/secret"
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("rs", sys.argv[1])
spec = importlib.util.spec_from_loader("rs", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
v = m.Vault()
for ok in ("svc", "1svc.prod", "a-b_c.d", "Z9"):
    v.path(ok)
for bad in ("", ".hidden", "-x", "../x", "a/b", "a b", "_x"):
    try:
        v.path(bad)
    except m.Stop:
        continue
    sys.exit(f"accepted {bad!r}")
PY

# the service replaces the old value during create(), and the vault group is edited meanwhile: the new value
# must still land in the vault, next to the hand edit
printf '#!/bin/sh\nprintf by-hook | "%s" set svc ZZ_SVC_NOTE\n' "$secret" >"$tmp/hook"; chmod +x "$tmp/hook"
before="$(val ZZ_SVC_TOKEN)"
ROTATE_SECRET_FAKE_AUTOREVOKE=1 ROTATE_SECRET_FAKE_HOOK="$tmp/hook" "$rs" --yes svc 2>/dev/null || fail "rotation with a concurrent edit failed"
after="$(val ZZ_SVC_TOKEN)"
[[ "$after" == fake-* && "$after" != "$before" ]] || fail "new value lost after the service replaced the old one"
[[ "$(val ZZ_SVC_NOTE)" == by-hook ]] || fail "concurrent hand edit lost"
grep -qx "$after" "$tmp/valid" || fail "new value not valid at the service"

# a group changed in the vault after rotate-secret read it is not overwritten from its older copy
printf 'by-hand-1' | "$secret" set stale ZZ_STALE_A
python3 - "$rs" "$secret" <<'PY' || fail "save over a changed vault group"
import importlib.machinery, importlib.util, subprocess, sys
loader = importlib.machinery.SourceFileLoader("rs", sys.argv[1])
spec = importlib.util.spec_from_loader("rs", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
v = m.Vault()
vals = v.load("stale")
subprocess.run([sys.argv[2], "set", "stale", "ZZ_STALE_B"], input=b"by-hand-2", check=True)
try:
    v.save("stale", {**vals, "ZZ_STALE_A": "rotated"})
except m.Stop:
    sys.exit(0)
sys.exit(1)
PY
[[ -n "$("$secret" run stale -- sh -c 'printf %s "${ZZ_STALE_B:-}"')" ]] || fail "hand edit lost"

echo "rotate-secret: all checks passed"
