#!/usr/bin/env bash
# pdfunlock (.bash_aliases) unlocks a password-protected PDF without putting the password in qpdf's argument
# list, where `ps` shows it. A wrapper logs every qpdf command line. Needs qpdf.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
real_qpdf="$(command -v qpdf)" || { echo "pdfunlock: SKIPPED (no qpdf)"; exit 0; }

pw="ZZ-pdf-pass-$RANDOM$RANDOM"
mkdir "$tmp/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/argv.log"\nexec "%s" "$@"\n' "$tmp" "$real_qpdf" >"$tmp/bin/qpdf"
chmod +x "$tmp/bin/qpdf"

python3 - "$tmp/plain.pdf" <<'PY'
import sys
objs = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>", b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 10 10]>>"]
out, offs = b"%PDF-1.4\n", []
for i, o in enumerate(objs, 1):
    offs.append(len(out)); out += b"%d 0 obj\n" % i + o + b"\nendobj\n"
x = len(out)
out += b"xref\n0 4\n0000000000 65535 f \n" + b"".join(b"%010d 00000 n \n" % o for o in offs)
out += b"trailer\n<</Size 4/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % x
open(sys.argv[1], "wb").write(out)
PY
[[ -s "$tmp/plain.pdf" ]] || fail "could not make a test PDF"
"$real_qpdf" --encrypt --user-password="$pw" --owner-password="$pw" --bits=256 -- "$tmp/plain.pdf" "$tmp/locked.pdf"

eval "$(sed -n '/^pdfunlock() {/,/^}/p' "$repo_root/.bash_aliases")"
PATH="$tmp/bin:$PATH"
printf '%s\n' "$pw" | pdfunlock "$tmp/locked.pdf" >/dev/null 2>&1 || true
[[ -s "$tmp/locked_unlocked.pdf" ]] || fail "PDF was not unlocked"
! "$real_qpdf" --is-encrypted "$tmp/locked_unlocked.pdf" 2>/dev/null || fail "unlocked PDF is still encrypted"
grep -q -- "$pw" "$tmp/argv.log" && fail "password was on the qpdf command line"
ls "${TMPDIR:-/tmp}"/pdfunlock.* >/dev/null 2>&1 && fail "password file left behind"

echo "pdfunlock: all checks passed"
