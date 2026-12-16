#!/usr/bin/env bash
# bin/cred-backup against a plain folder (CRED_BACKUP_DIR), never the disk image or the keychain: repeated
# backups of one path each keep their own copy, a symlink backs up its target, and nothing stored is an error.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cb="$repo_root/bin/cred-backup"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
export CRED_BACKUP_DIR="$tmp/store"

mkdir "$tmp/src"
printf 'version-one' >"$tmp/src/cred"
"$cb" add "$tmp/src/cred" >/dev/null || fail "first backup"
printf 'version-two' >"$tmp/src/cred"
"$cb" add "$tmp/src/cred" >/dev/null || fail "second backup"

[[ "$(grep -c "$tmp/src/cred" "$CRED_BACKUP_DIR/MANIFEST.tsv")" == 2 ]] || fail "manifest does not list both backups"
[[ "$(find "$CRED_BACKUP_DIR/files" -type f -name cred | wc -l | tr -d ' ')" == 2 ]] || fail "second backup overwrote the first"
grep -rq version-one "$CRED_BACKUP_DIR/files" || fail "first version lost"

# a symlink argument backs up the content it points to
ln -s "$tmp/src/cred" "$tmp/src/link"
out="$("$cb" add "$tmp/src/link")" || fail "symlink backup failed"
[[ "$out" == "backed up 1 file(s)" ]] || fail "symlink: $out"
found="$(find "$CRED_BACKUP_DIR/files" -type f -name link)"
[[ -n "$found" && "$(cat "$found")" == version-two ]] || fail "symlink target content not stored"

# nothing stored is an error, not a success
"$cb" add "$tmp/src/missing" 2>/dev/null && fail "missing path reported success"
ln -s "$tmp/src/gone" "$tmp/src/dangling"
"$cb" add "$tmp/src/dangling" 2>/dev/null && fail "dangling symlink reported success"

echo "cred-backup: all checks passed"
