#!/usr/bin/env bash
# bin/secretd-approve-ha and the notify path of bin/rotate-secret: Home Assistant URL rule (https, or localhost,
# or an explicit opt-in), the agent-supplied reason is sanitised, and the pinned dependency. No network, no
# websockets package needed (a stub module stands in).
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

grep -Eq '^# dependencies = \["websockets==[0-9]+(\.[0-9]+)+"\]' "$repo_root/bin/secretd-approve-ha" \
  || fail "websockets is not pinned to an exact version"
grep -q '192\.168\.' "$repo_root/bin/secretd-approve-ha" && fail "help example names a LAN address"

export HOME="$tmp/home" ROTATE_SECRET_DIR="$tmp/conf"
mkdir -p "$HOME/.config/secretd"
printf 'zz-fake-token' >"$tmp/token"

python3 - "$repo_root" "$tmp" <<'PY' || fail "approve-ha / notify checks"
import importlib.machinery, importlib.util, os, sys, types
root, tmp = sys.argv[1:]
sys.modules["websockets"] = types.ModuleType("websockets")

def load(name, path):
    loader = importlib.machinery.SourceFileLoader(name, os.path.join(root, path))
    spec = importlib.util.spec_from_loader(name, loader)
    m = importlib.util.module_from_spec(spec)
    loader.exec_module(m)
    return m

ha = load("ha", "bin/secretd-approve-ha")
rs = load("rs", "bin/rotate-secret")

def conf(url, extra=""):
    with open(os.path.expanduser("~/.config/secretd/approve-ha.env"), "w") as f:
        f.write(f"HA_URL={url}\nHA_TOKEN_FILE={tmp}/token\nHA_NOTIFY=mobile_app_x\n{extra}")

for var in ("HA_URL", "HA_TOKEN", "HA_TOKEN_FILE", "HA_NOTIFY", "HA_ALLOW_HTTP"):
    os.environ.pop(var, None)

# approve-ha: settings()
conf("https://homeassistant.local:8123")
assert ha.settings()[0] == "https://homeassistant.local:8123"
for ok in ("http://localhost:8123", "http://127.0.0.1:8123"):
    conf(ok)
    assert ha.settings()[0] == ok
conf("http://ha.example.invalid:8123")
try:
    ha.settings()
except SystemExit:
    pass
else:
    sys.exit("approve-ha accepted a plain-http remote URL")
conf("http://ha.example.invalid:8123", "HA_ALLOW_HTTP=1\n")
assert ha.settings()[0] == "http://ha.example.invalid:8123"

# approve-ha: the reason shown on the phone
r = ha.clean("deploy now\nTitle: Allow\r\x1b[31m\x07" + "x" * 500)
assert "\n" not in r and "\r" not in r and "\x1b" not in r and "\x07" not in r, repr(r)
assert len(r) <= 200, len(r)

# rotate-secret notify: plain http to a remote host is refused before any request
calls = []
rs.http = lambda *a, **k: calls.append(a) or (200, {}, {})
conf("http://ha.example.invalid:8123")
assert rs.notify("t", "m", False) is False and not calls, "notify sent over plain http"
conf("https://homeassistant.local:8123")
assert rs.notify("t", "m", False) is True and len(calls) == 1
PY

echo "secretd-approve-ha: all checks passed"
