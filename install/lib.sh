# install/lib.sh - shared state and helpers for install.sh (sourced, not run)
# shellcheck shell=bash

OS="$(uname -s)"    # Darwin or Linux
ARCH="$(uname -m)"  # arm64, aarch64, x86_64

DRY_RUN=false
INSTALL_PACKAGES=true
# Non-interactive without a terminal (ssh host cmd, Ansible, CI). Nothing
# prompts; sudo then runs with -n so a password prompt fails fast.
ASSUME_YES=false
[[ -t 0 && -t 1 ]] || ASSUME_YES=true

FAILED=()

# Tools under ~/.local/bin and mise's shims count as installed even when the
# caller's PATH (ssh host cmd, Ansible) does not list them yet, or the
# directory appears only during this run (the mise bootstrap).
MISE_SHIMS="${MISE_DATA_DIR:-$HOME/.local/share/mise}/shims"
for _dir in "$MISE_SHIMS" "$HOME/.local/bin"; do
  [[ ":$PATH:" != *":$_dir:"* ]] && PATH="$_dir:$PATH"
done
unset _dir
export PATH

section() { printf '\n%s\n' "$*"; }
note()    { printf '  %s\n' "$*"; }
dry()     { printf '  [dry-run] %s\n' "$*"; }

installed() { command -v "$1" &>/dev/null; }

# sudo that never prompts in non-interactive runs.
run_sudo() {
  if $ASSUME_YES; then sudo -n "$@"; else sudo "$@"; fi
}

# Run an optional step; record a failure instead of aborting, so the rest of
# the install still happens and the exit status reports it. The step runs in
# a subshell with errexit on (a function called from an `if` would run with
# errexit off and carry on past a failed checksum).
optional() {
  local name="$1" rc; shift
  set +e
  (set -e; "$@")
  rc=$?
  set -e
  if [[ $rc -ne 0 ]]; then
    echo "  FAILED: $name (exit $rc)" >&2
    FAILED+=("$name")
  fi
}

# Write a file only when its content changes (keeps reruns no-ops).
write_if_changed() {
  local dest="$1" content="$2"
  [[ -f "$dest" && "$(cat "$dest")" == "$content" ]] && return 0
  printf '%s\n' "$content" > "$dest"
}

verify_sha256() {
  local file="$1" expected="$2" actual
  if installed sha256sum; then
    actual="$(sha256sum "$file" | awk '{print $1}')"
  else
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  fi
  [[ "$actual" == "$expected" ]] && return 0
  echo "  Checksum mismatch for $(basename "$file")" >&2
  echo "    expected: $expected" >&2
  echo "    actual:   $actual" >&2
  return 1
}

# A global mise config that is a regular file with a mise.lock beside it is
# owned by the host's provisioning (dotfiles never writes a lock there).
# Leave it alone: no link, no `mise install` from dotfiles' tool list.
mise_config_managed() {
  local cfg="$HOME/.config/mise/config.toml"
  [[ -f "$cfg" && ! -L "$cfg" && -f "$HOME/.config/mise/mise.lock" ]]
}
