#!/usr/bin/env bash
# bin/agent-user-setup: which folders it closes (--dirs, no sudo needed), that
# it refuses unsafe ones before changing anything, and that install.sh never
# runs the agent setup (it is opt-in).
set -euo pipefail
# cspell:ignore projs

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { echo "FAIL: $*" >&2; exit 1; }
# Not under mktemp -d: macOS puts that in /private/var, which the script refuses as a system folder.
mkdir -p "$repo_root/test/tmp"
tmp="$(cd "$(mktemp -d "$repo_root/test/tmp/agent-user-setup.XXXXXX")" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
home="$tmp/home"; mkdir -p "$home" "$tmp/projs" "$tmp/work"
ln -s "$tmp/projs" "$tmp/link"

for sh in bash /bin/bash; do
  dirs() { env -u AGENT_PRIVATE_DIRS AGENT_SETUP_OWNER_HOME="$home" "$sh" "$repo_root/bin/agent-user-setup" --dirs; }
  with() { env AGENT_SETUP_OWNER_HOME="$home" AGENT_PRIVATE_DIRS="$1" "$sh" "$repo_root/bin/agent-user-setup" --dirs; }

  rm -f "$home/.bash_local"
  [[ "$(dirs)" == "$home" ]] || fail "$sh: default is not just the home folder: $(dirs)"

  [[ "$(with "$tmp/projs:$tmp/work")" == "$home"$'\n'"$tmp/projs"$'\n'"$tmp/work" ]] || fail "$sh: env list"

  printf 'export AGENT_PRIVATE_DIRS="%s"   # projects\n' "$tmp/projs" > "$home/.bash_local"
  [[ "$(dirs)" == "$home"$'\n'"$tmp/projs" ]] || fail "$sh: ~/.bash_local not read: $(dirs)"
  [[ "$(with "")" == "$home" ]] || fail "$sh: an empty AGENT_PRIVATE_DIRS should override ~/.bash_local"

  for bad in /opt / /usr/local relative/dir "$tmp/missing" "$tmp/link" /Users/Shared; do
    if out="$(with "$bad" 2>&1)"; then fail "$sh: accepted $bad"; fi
    grep -q 'agent-user-setup:' <<<"$out" || fail "$sh: no reason given for $bad"
  done

  # An unsafe folder stops the run before anything else (no sudo needed to see it).
  out="$(env AGENT_SETUP_OWNER_HOME="$home" AGENT_PRIVATE_DIRS=/opt "$sh" "$repo_root/bin/agent-user-setup" 2>&1)" && fail "$sh: ran with /opt"
  grep -q 'nothing changed' <<<"$out" || fail "$sh: no 'nothing changed' message: $out"
done

# Opt-in: the installer never runs the agent setup or the egress rules.
if grep -n -E 'agent-user-setup|agent-egress' "$repo_root/install.sh" "$repo_root"/install/*; then
  fail "install.sh runs the agent setup; it must stay opt-in"
fi

echo "agent-user-setup closes the right folders and stays opt-in"
