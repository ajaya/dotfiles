#!/usr/bin/env bash
# bin/secretd agent lease, driven through bin/agent-secret, in a throwaway vault with a plain age key.
# The test user plays the agent (--allow-user "$USER"). Needs sops, age and python3.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
secret="$repo_root/bin/secret"
secretd="$repo_root/bin/secretd"
client="$repo_root/bin/agent-secret"
tmp="$(mktemp -d)"
export SECRETS_DIR="$tmp/vault" SECRETD_SOCKET="$tmp/agent.sock"
trap '"$secretd" close >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

age-keygen -o "$tmp/recovery.txt" 2>/dev/null
"$secret" init --plain --recovery "$(age-keygen -y "$tmp/recovery.txt")" >/dev/null
printf 'agent-tok-1' | "$secret" set ci-agent ZZ_AGENT_TOKEN
printf 'prod-pass-22' | "$secret" set prod ZZ_PROD_PASSWORD
printf 'stand-33' | "$secret" set extra ZZ_EXTRA_TOKEN
printf 'never-44' | "$secret" set bank ZZ_BANK_KEY
echo bank >"$SECRETS_DIR/never-grant"

mkdir -m 700 "$SECRETS_DIR/actions"
cat >"$SECRETS_DIR/actions/deploy" <<'EOF'
#!/bin/sh
echo "deploying $1 with $ZZ_PROD_PASSWORD"
EOF
chmod 700 "$SECRETS_DIR/actions/deploy"
# shellcheck disable=SC2016  # literal $1 for the generated script
printf '#!/bin/sh\n[ "$1" = extra ] || exit 1\ngrep -q yes "%s/answer"\n' "$tmp" >"$tmp/approver"
chmod 700 "$tmp/approver"

# refusals before anything starts
"$secretd" open --for 1m --raw prod --allow-user "$USER" 2>/dev/null && fail "raw grant of a non-agent group"
"$secretd" open --for 1m --action deploy=bank --allow-user "$USER" 2>/dev/null && fail "never-grant group served"
"$secretd" open --for 1m --standby extra --allow-user "$USER" 2>/dev/null && fail "standby without approver"
"$secretd" open --for 25h --raw ci-agent --allow-user "$USER" 2>/dev/null && fail "lease over 24h"

"$secretd" open --for 2m --raw ci-agent --action deploy=prod --standby extra --approver "$tmp/approver" \
  --allow-user "$USER" >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do [[ -S "$SECRETD_SOCKET" ]] && break; sleep 0.2; done

# raw grant reaches the command; nothing else does
[[ "$("$client" run ci-agent -- sh -c 'printf %s "$ZZ_AGENT_TOKEN"')" == agent-tok-1 ]] || fail "raw grant"
"$client" run prod -- true 2>/dev/null && fail "action group handed out raw"
"$client" run bank -- true 2>/dev/null && fail "never-grant handed out"

# action runs with the secret; its output comes back redacted
out="$("$client" exec deploy web1)"
[[ "$out" == *"deploying web1 with «redacted»"* ]] || fail "action output: not redacted or not run"
"$client" exec nosuch 2>/dev/null && fail "unknown action ran"

# standby: denied, then approved
echo no >"$tmp/answer"
"$client" request extra "test" 2>/dev/null && fail "standby granted without approval"
"$client" run extra -- true 2>/dev/null && fail "standby usable before approval"
echo yes >"$tmp/answer"
"$client" request extra "test" >/dev/null || fail "approval not honoured"
[[ "$("$client" run extra -- sh -c 'printf %s "$ZZ_EXTRA_TOKEN"')" == stand-33 ]] || fail "approved standby"
"$client" request prod "x" 2>/dev/null && fail "non-standby group requested"

# audit: every request, never a value
log="$SECRETS_DIR/audit.log"
grep -q '"op": "exec"' "$log" || fail "exec not audited"
grep -q 'denied by approver' "$log" || fail "denial not audited"
grep -q -E 'agent-tok-1|prod-pass-22|stand-33|never-44' "$log" && fail "value in audit log"

"$secretd" close >/dev/null
"$client" ls 2>/dev/null && fail "lease still answering after close"

echo "secretd: all checks passed"
