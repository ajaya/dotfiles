#!/usr/bin/env bash
# bin/secret: init, set, import, ls, run, unset, with a plain age key (no Secure Enclave)
# in a throwaway directory. Needs sops and age.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
secret="$repo_root/bin/secret"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export SECRETS_DIR="$tmp/vault"

fail() { echo "FAIL: $*" >&2; exit 1; }

age-keygen -o "$tmp/recovery.txt" 2>/dev/null
recovery="$(age-keygen -y "$tmp/recovery.txt")"

# init
"$secret" init --plain --recovery "$recovery" >/dev/null
[[ -f "$SECRETS_DIR/identity.txt" ]] || fail "no identity"
[[ "$(stat -c %a "$SECRETS_DIR" 2>/dev/null || stat -f %Lp "$SECRETS_DIR")" == 700 ]] || fail "vault dir not 700"
grep -q "$recovery" "$SECRETS_DIR/.sops.yaml" || fail "recovery recipient missing from .sops.yaml"
"$secret" init --plain --recovery "$recovery" >/dev/null 2>&1 && fail "second init should refuse"

# set from stdin, new group and existing group
printf 'tok-123' | "$secret" set demo API_TOKEN
# shellcheck disable=SC2016  # literal $ on purpose
printf 'two words "and" $dollar' | "$secret" set demo OTHER_VALUE
grep -q 'tok-123' "$SECRETS_DIR/demo.env" && fail "plaintext value on disk"
grep -q '^API_TOKEN=ENC\[' "$SECRETS_DIR/demo.env" || fail "value not encrypted"

# import: export lines, quotes, comments; references and substitutions are skipped
cat > "$tmp/old-secrets" <<'EOF'
# a comment
export CF_API_TOKEN="cf-abc"
PLAIN=plain-value
export SINGLE='single quoted'
export REF="$HOME/x"
export SUB="$(cat /etc/hosts)"
export EMPTY=""
EOF
out="$("$secret" import cloud "$tmp/old-secrets" 2>&1)"
grep -q 'REF' <<<"$out" || fail "import did not report skipped REF"
grep -q 'SUB' <<<"$out" || fail "import did not report skipped SUB"

# import from a pipe (process substitution), so a subset never touches disk
"$secret" import piped <(printf 'export PIPED_TOKEN="p-1"\n') >/dev/null
[[ "$("$secret" ls piped)" == 'piped: PIPED_TOKEN' ]] || fail "import from a pipe failed"
rm "$SECRETS_DIR/piped.env"

# ls shows names only, never values
listing="$("$secret" ls)"
grep -q '^cloud: CF_API_TOKEN PLAIN SINGLE$' <<<"$listing" || fail "ls cloud wrong: $listing"
grep -q '^demo: API_TOKEN OTHER_VALUE$' <<<"$listing" || fail "ls demo wrong: $listing"
grep -q -E 'tok-123|cf-abc' <<<"$listing" && fail "ls printed a value"

# run: values exported, arguments passed exactly, exit status kept, several groups
got="$("$secret" run demo,cloud -- bash -c 'printf "%s|%s|%s|%s" "$API_TOKEN" "$OTHER_VALUE" "$CF_API_TOKEN" "$1"' _ 'arg with  spaces')"
# shellcheck disable=SC2016  # literal $ on purpose
[[ "$got" == 'tok-123|two words "and" $dollar|cf-abc|arg with  spaces' ]] || fail "run env/args wrong: $got"
"$secret" run demo -- bash -c 'exit 7' && fail "exit status lost" || [[ $? == 7 ]] || fail "exit status not 7"
# run hands the command only the groups asked for, and not the vault's own key file path
# (the old check of this test shell's own variable could never fail: `run` execs in a child)
# shellcheck disable=SC2016  # literal $ for the child shell
got="$("$secret" run cloud -- sh -c 'printf "%s|%s" "${API_TOKEN:-}" "${SOPS_AGE_KEY_FILE:-}"')"
[[ "$got" == "|" ]] || fail "run leaked another group or the vault key path to the command: $got"

# the recovery key alone decrypts (identity lost)
grep -q '^API_TOKEN=tok-123$' <<<"$(SOPS_AGE_KEY_FILE="$tmp/recovery.txt" sops decrypt "$SECRETS_DIR/demo.env")" \
  || fail "recovery key cannot decrypt"

# overwrite and unset
printf 'tok-456' | "$secret" set demo API_TOKEN
[[ "$("$secret" run demo -- bash -c 'printf %s "$API_TOKEN"')" == tok-456 ]] || fail "overwrite failed"
"$secret" unset demo OTHER_VALUE
[[ "$("$secret" ls demo)" == 'demo: API_TOKEN' ]] || fail "unset failed"
"$secret" unset demo API_TOKEN
[[ ! -e "$SECRETS_DIR/demo.env" ]] || fail "empty group not removed"

# unlock: values served from memory without decrypting; always-ask groups refused; lock forgets
export SECRETD_UNLOCK_SOCKET="$tmp/u.sock" SECRETD_NO_LOCK_WATCH=1
printf 'tok-789' | "$secret" set devgrp DEV_TOKEN
printf 'cf-000' | "$secret" set cloud ZZ_TEST_CLOUD_TOKEN
echo cloud >"$SECRETS_DIR/always-ask"
"$secret" unlock cloud 2>/dev/null && fail "unlocked an always-ask group"
"$secret" unlock devgrp --for 1m >/dev/null
mv "$SECRETS_DIR/identity.txt" "$tmp/identity.saved"; : >"$SECRETS_DIR/identity.txt"  # decrypting now fails
[[ "$("$secret" run devgrp -- bash -c 'printf %s "$DEV_TOKEN"')" == tok-789 ]] || fail "unlocked group not used"
[[ "$(env -u ZZ_TEST_CLOUD_TOKEN "$secret" run --if-unlocked devgrp,cloud -- bash -c 'printf %s "${DEV_TOKEN:-}|${ZZ_TEST_CLOUD_TOKEN:-unset}"')" == 'tok-789|unset' ]] \
  || fail "--if-unlocked did not skip the locked group quietly"
"$secret" lock >/dev/null
"$secret" run devgrp -- true 2>/dev/null && fail "group still usable after lock"
mv "$tmp/identity.saved" "$SECRETS_DIR/identity.txt"
grep -q '"op": "get"' "$SECRETS_DIR/audit.log" || fail "no audit entry"
grep -q 'tok-789' "$SECRETS_DIR/audit.log" && fail "value in audit log"

# decryption fails (wrong key, cancelled Touch ID): nothing is written, run does not start
before="$(cat "$SECRETS_DIR/cloud.env")"
mv "$SECRETS_DIR/identity.txt" "$tmp/identity.saved"; age-keygen -o "$SECRETS_DIR/identity.txt" 2>/dev/null
printf 'x' | "$secret" set cloud NEW_ONE 2>/dev/null && fail "set succeeded without decrypting"
[[ "$(cat "$SECRETS_DIR/cloud.env")" == "$before" ]] || fail "group changed after a failed decrypt"
"$secret" run cloud -- true 2>/dev/null && fail "run started without its values"
mv "$tmp/identity.saved" "$SECRETS_DIR/identity.txt"

# bad input
printf 'x' | "$secret" set demo 'BAD-NAME' 2>/dev/null && fail "accepted invalid name"
"$secret" run missing-group -- true 2>/dev/null && fail "ran with a missing group"

echo "secret: all checks passed"
