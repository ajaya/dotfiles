#!/usr/bin/env bash
# install.sh runs under the bash a fresh Mac has (3.2 in /bin/bash; the newer
# one only arrives with the Brewfile): no mapfile, no empty-array errors.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ -x /bin/bash && "$(/bin/bash -c 'echo ${BASH_VERSINFO[0]}')" == 3 ]] || { echo "skipped: /bin/bash is not bash 3"; exit 0; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if ! HOME="$tmp/home" PATH="/usr/bin:/bin" DOTFILES_VSCODE_USER_DIR="$tmp/vscode" \
  /bin/bash "$repo_root/install.sh" --dry-run > "$tmp/log" 2>&1; then
  echo "FAIL: install.sh --dry-run under /bin/bash 3.2:" >&2
  tail -5 "$tmp/log" >&2
  exit 1
fi
grep -E 'command not found|unbound variable|bad substitution' "$tmp/log" >&2 && { echo "FAIL: bash 3.2 errors above" >&2; exit 1; }
echo "install.sh --dry-run works under /bin/bash 3.2"
