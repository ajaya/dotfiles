#!/usr/bin/env bash
# bin/git-secret-scan as config-based hooks in a throwaway repository: blocks a staged secret, lets clean
# commits through, keeps the repository's own hook running, blocks a push of a commit that has a secret.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scan="$repo_root/bin/git-secret-scan"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
command -v gitleaks >/dev/null || { echo "git-secret-scan: SKIPPED (no gitleaks)"; exit 0; }

export GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name t; git config --global user.email t@example.invalid
git config --global commit.gpgsign false; git config --global init.defaultBranch master
git config --global hook.secret-scan-commit.event pre-commit
git config --global hook.secret-scan-commit.command "$scan pre-commit"
git config --global hook.secret-scan-push.event pre-push
git config --global hook.secret-scan-push.command "$scan pre-push"

git init -q --bare "$tmp/remote.git"
git init -q "$tmp/w" && cd "$tmp/w"
git remote add origin "$tmp/remote.git"
printf '#!/bin/sh\necho own-hook-ran >>"%s/own"\n' "$tmp" >.git/hooks/pre-commit && chmod +x .git/hooks/pre-commit

fake="ghp_$(python3 -c 'import secrets,string;print("".join(secrets.choice(string.ascii_letters+string.digits) for _ in range(36)))')"

echo hello >a.txt && git add a.txt
git commit -qm clean 2>/dev/null || fail "clean commit blocked"
grep -q own-hook-ran "$tmp/own" || fail "repository's own hook did not run"

echo "token = \"$fake\"" >b.txt && git add b.txt
git commit -qm leak 2>"$tmp/err" && fail "commit with a secret went through"
grep -q "$fake" "$tmp/err" && fail "finding shown unredacted"
git push -q origin master 2>/dev/null || fail "clean push blocked"

SKIP_SECRET_SCAN=1 git commit -qm leak 2>/dev/null || fail "SKIP_SECRET_SCAN did not skip"
git push -q origin master 2>/dev/null && fail "push of a commit with a secret went through"

# fail closed: no gitleaks on PATH blocks the commit, with the explicit opt-out named
stub="$tmp/stub"; mkdir "$stub"
ln -s "$(command -v git)" "$stub/git"; ln -s "$(command -v bash)" "$stub/bash"
echo "more" >c.txt && git add c.txt
PATH="$stub" git commit -qm nogitleaks 2>"$tmp/err" && fail "commit went through with gitleaks missing"
grep -q "git-secret-scan: gitleaks not found" "$tmp/err" || fail "block did not come from the scan: $(cat "$tmp/err")"
grep -q SKIP_SECRET_SCAN "$tmp/err" || fail "missing-gitleaks message does not name SKIP_SECRET_SCAN"
PATH="$stub" SKIP_SECRET_SCAN=1 git commit -qm nogitleaks 2>/dev/null || fail "SKIP_SECRET_SCAN did not skip with gitleaks missing"

# a pinned gitleaks wins over a planted one on PATH
mkdir "$tmp/planted"
printf '#!/bin/sh\ntouch "%s/planted-ran"\nexit 0\n' "$tmp" >"$tmp/planted/gitleaks"
printf '#!/bin/sh\ntouch "%s/pinned-ran"\nexit 0\n' "$tmp" >"$tmp/pinned-gitleaks"
chmod +x "$tmp/planted/gitleaks" "$tmp/pinned-gitleaks"
echo "again" >d.txt && git add d.txt
PATH="$tmp/planted:$PATH" GIT_SECRET_SCAN_GITLEAKS="$tmp/pinned-gitleaks" git commit -qm pinned 2>/dev/null || fail "pinned commit blocked"
[[ -e "$tmp/pinned-ran" ]] || fail "pinned gitleaks did not run"
[[ ! -e "$tmp/planted-ran" ]] || fail "gitleaks from PATH ran although one is pinned"

# pre-push when the remote tip is not held locally: still scans the unpushed commits
git reset -q --hard HEAD
echo "token = \"$fake\"" >e.txt && git add e.txt && SKIP_SECRET_SCAN=1 git commit -qm leak2
head_sha="$(git rev-parse HEAD)"
printf 'refs/heads/master %s refs/heads/master %s\n' "$head_sha" 1111111111111111111111111111111111111111 \
  | "$scan" pre-push 2>"$tmp/err" && fail "pre-push skipped a commit with a secret when the remote tip is unknown"
grep -q "possible secret found" "$tmp/err" || fail "pre-push block did not come from the scan: $(cat "$tmp/err")"

echo "git-secret-scan: all checks passed"
