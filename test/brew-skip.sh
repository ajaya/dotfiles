#!/usr/bin/env bash
# install/brew-skip.py lists the Brewfile entries installed by other means
# (and only those), using a fake brew.
set -euo pipefail
# cspell:ignore zzother zzmissing Zzmissing zzcli zzbrewed zzapp Zzapp zzcaskbrewed zznowhere

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { echo "FAIL: $*" >&2; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/other" "$tmp/apps/Ollama.app" "$tmp/apps/Zzapp.app"

# Fake brew: "zzbrewed" and cask "zzcaskbrewed" are installed by brew; cask
# metadata gives zzapp an app, zzcli a command and zzmissing an app nobody has.
cat > "$tmp/bin/brew" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "list --formula -1") echo zzbrewed ;;
  "list --cask -1")    echo zzcaskbrewed ;;
  info\ --cask*) cat <<'JSON'
{"casks": [
  {"token": "zzapp", "artifacts": [{"app": ["Zzapp.app"], "target": "/Applications/Zzapp.app"}]},
  {"token": "zzcli", "artifacts": [{"command_wrapper": ["zzcli", {"executable": "x"}], "target": "/opt/x/bin/zzcli"}]},
  {"token": "zzmissing", "artifacts": [{"app": ["Zzmissing.app"]}, {"binary": ["bin/zzm"], "target": "/opt/x/bin/zzm"}]}
]}
JSON
  ;;
esac
EOF
for c in zzother zzcli zzbrewed; do printf '#!/bin/sh\n' > "$tmp/other/$c"; chmod +x "$tmp/other/$c"; done
chmod +x "$tmp/bin/brew"

cat > "$tmp/Brewfile" <<'EOF'
tap "some/tap"
brew "zzother"            # on PATH, not from brew: skipped
brew "some/tap/zzother"   # tap-qualified name: skipped too
brew "bash"               # only the system copy: kept
brew "zzbrewed"           # installed by brew: kept (bundle upgrades it)
brew "zznowhere"          # not installed: kept
cask "zzapp"              # app present: skipped
cask "zzcli"              # command present: skipped
cask "zzcaskbrewed"       # installed by brew: kept
cask "zzmissing"          # nothing present: kept
EOF

out="$(BREW="$tmp/bin/brew" DOTFILES_APP_DIRS="$tmp/apps" PATH="$tmp/other:/usr/bin:/bin" \
  python3 -I "$repo_root/install/brew-skip.py" "$tmp/Brewfile" 2>"$tmp/err")"

# stdout: exactly the entries to skip, named as the Brewfile writes them.
expected=$'brew zzother\nbrew some/tap/zzother\ncask zzapp\ncask zzcli'
[[ "$out" == "$expected" ]] || fail "skip list: $out"
grep -q "skipped cask zzapp: already installed at $tmp/apps/Zzapp.app" "$tmp/err" || fail "no app reason: $(cat "$tmp/err")"
grep -q "skipped cask zzcli: already installed at $tmp/other/zzcli" "$tmp/err" || fail "no command reason"
[[ "$(wc -l < "$tmp/err")" -eq 4 ]] || fail "expected 4 skips: $(cat "$tmp/err")"

# brew failing (no output) skips nothing rather than guessing.
out="$(BREW=/usr/bin/false DOTFILES_APP_DIRS="$tmp/apps" PATH="/usr/bin:/bin" \
  python3 -I "$repo_root/install/brew-skip.py" "$tmp/Brewfile" 2>/dev/null)"
[[ -z "$out" ]] || fail "skipped entries when brew fails: $out"

echo "brew-skip keeps and drops the expected entries"
