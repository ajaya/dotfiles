#!/usr/bin/env bash
# bin/agent-run removes credential-like variables and keeps the rest.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
run="$repo_root/bin/agent-run"
fail() { echo "FAIL: $*" >&2; exit 1; }

out="$(env CF_API_TOKEN=t1 OPENAI_API_KEY=t2 BW_SESSION=t3 CR_PAT=t4 DB_PASSWORD=t5 github_token=t6 \
  DATABASE_URL=t7 KEEP_ME_TOKEN=t8 AGENT_RUN_KEEP=KEEP_ME_TOKEN \
  ATUIN_SESSION=s1 PLAIN_SETTING=p1 CLAUDE_CONFIG_DIR=/x/.claude.CS CODEX_HOME=/x/.codex.CS SSH_AUTH_SOCK=/x/sock \
  "$run" env)"

for n in CF_API_TOKEN OPENAI_API_KEY BW_SESSION CR_PAT DB_PASSWORD github_token DATABASE_URL; do
  grep -q "^$n=" <<<"$out" && fail "$n was not removed"
done
for n in ATUIN_SESSION PLAIN_SETTING CLAUDE_CONFIG_DIR CODEX_HOME SSH_AUTH_SOCK KEEP_ME_TOKEN PATH HOME; do
  grep -q "^$n=" <<<"$out" || fail "$n was removed"
done
grep -q '^CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1$' <<<"$out" || fail "scrub flag not set"

# shellcheck disable=SC2016  # literal $ on purpose
args="$("$run" bash -c 'printf "%s|" "$@"' _ 'a b' '$c')"
# shellcheck disable=SC2016  # literal $ on purpose
[[ "$args" == 'a b|$c|' ]] || fail "arguments changed: $args"

"$run" bash -c 'exit 5' && fail "exit status lost" || [[ $? == 5 ]] || fail "exit status not 5"

names="$(env SOME_SECRET=hidden-value AGENT_RUN_VERBOSE=1 "$run" true 2>&1)"
grep -q 'SOME_SECRET' <<<"$names" || fail "verbose did not name the variable"
grep -q 'hidden-value' <<<"$names" && fail "verbose printed a value"

echo "agent-run: all checks passed"
