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
export SECRETD_UNLOCK_SOCKET="$tmp/unlock.sock" SECRETD_NO_LOCK_WATCH=1
trap '"$secretd" lock >/dev/null 2>&1 || true; "$secretd" close >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }

age-keygen -o "$tmp/recovery.txt" 2>/dev/null
"$secret" init --plain --recovery "$(age-keygen -y "$tmp/recovery.txt")" >/dev/null
printf 'agent-tok-1' | "$secret" set ci-agent ZZ_AGENT_TOKEN
printf 'prod-pass-22' | "$secret" set prod ZZ_PROD_PASSWORD
printf 'stand-33' | "$secret" set extra ZZ_EXTRA_TOKEN
printf 'never-44' | "$secret" set bank ZZ_BANK_KEY
printf 'ask-55' | "$secret" set askme ZZ_ASK_KEY
echo bank >"$SECRETS_DIR/never-grant"
echo askme >"$SECRETS_DIR/always-ask"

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
"$secretd" open --for 1m --action deploy=askme --allow-user "$USER" 2>"$tmp/err" && fail "always-ask group served as action"
grep -q 'always-ask' "$tmp/err" || fail "always-ask refusal not explained: $(cat "$tmp/err")"
"$secretd" open --for 1m --raw askme --allow-user "$USER" 2>/dev/null && fail "always-ask group served raw"
"$secretd" open --for 1m --standby askme --approver "$tmp/approver" --allow-user "$USER" 2>/dev/null && fail "always-ask group on standby"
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

# a vault file changed after unlock is not served from the old in-memory copy (owner unlock and agent lease)
"$secretd" unlock prod --for 2m >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do [[ -S "$SECRETD_UNLOCK_SOCKET" ]] && break; sleep 0.2; done
grep -qx 'ZZ_PROD_PASSWORD=prod-pass-22' <<<"$("$secretd" get prod)" || fail "unlocked group not served"
printf 'prod-pass-NEW' | "$secret" set prod ZZ_PROD_PASSWORD
"$secretd" get prod >"$tmp/stale.out" 2>/dev/null && fail "stale unlocked group served after secret set"
grep -q 'prod-pass-22' "$tmp/stale.out" && fail "stale value printed"
printf 'agent-tok-NEW' | "$secret" set ci-agent ZZ_AGENT_TOKEN
"$client" run ci-agent -- true 2>/dev/null && fail "stale agent raw grant served after secret set"
"$client" exec deploy web1 >"$tmp/stale.out" 2>/dev/null && fail "action ran with a stale group"
grep -q 'prod-pass-22' "$tmp/stale.out" && fail "action got the stale value"
grep -q 'stale' "$log" || fail "stale refusal not audited"

"$secretd" close >/dev/null
"$client" ls 2>/dev/null && fail "lease still answering after close"

# shutting down removes the socket and pid file even when the audit log cannot be written; and the agent socket
# folder must belong to the user running secretd
python3 - "$secretd" "$tmp" <<'PY' || fail "stop_server / socket folder checks"
import importlib.machinery, importlib.util, os, sys
loader = importlib.machinery.SourceFileLoader("sd", sys.argv[1])
spec = importlib.util.spec_from_loader("sd", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
d = os.path.join(sys.argv[2], "stopdir")
os.mkdir(d)
m.SOCKETS["agent"] = os.path.join(d, "s.sock")
m.SECRETS_DIR = d
m.LEASE = m.Lease("agent", 0, {}, {}, {}, None, {}, set())
for p in (m.SOCKETS["agent"], m.pidfile("agent")):
    open(p, "w").close()
def boom(entry):
    raise OSError("audit log unwritable")
m.audit = boom
exited = []
m.os._exit = lambda code: exited.append(code)
try:
    m.stop_server("test")
except OSError:
    pass
assert exited == [0], "did not exit"
assert not os.path.exists(m.SOCKETS["agent"]) and not os.path.exists(m.pidfile("agent")), "socket or pid file left"
m.check_socket_dir(d)  # ours: fine
real = os.getuid
m.os.getuid = lambda: real() + 1
try:
    m.check_socket_dir(d)
except SystemExit:
    pass
else:
    sys.exit("accepted a socket folder owned by someone else")
PY

echo "secretd: all checks passed"
