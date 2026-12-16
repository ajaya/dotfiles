# install/git.sh - machine-local Git settings in ~/.gitconfig.local
# shellcheck shell=bash
#
# The tracked .gitconfig includes ~/.gitconfig.local; everything that depends
# on the machine (credentials, GPG, pager, identity) goes there.

GIT_LOCAL="$HOME/.gitconfig.local"
GIT_SIGNING=false

# Set a key only when its values differ (reruns leave the file untouched).
# Several values set a multi-valued key in that order; no value removes it.
git_local_set() {
  local key="$1"; shift
  local want have value
  want="$(printf '%s\n' "$@")"
  [[ $# -eq 0 ]] && want=""
  have="$(git config --file "$GIT_LOCAL" --get-all "$key" 2>/dev/null || true)"
  [[ "$have" == "$want" ]] && return 0
  git config --file "$GIT_LOCAL" --unset-all "$key" >/dev/null 2>&1 || true
  for value in "$@"; do
    git config --file "$GIT_LOCAL" --add "$key" "$value"
  done
}

# HTTPS credentials. Each host's own CLI supplies its token: gh for GitHub,
# glab for the hosts in DOTFILES_GITLAB_HOSTS ("a.example b.example"), called
# through mise's shims so upgrades and GUI apps keep working. The leading
# empty value drops helpers inherited from system config. Linux keeps an
# existing ~/.git-credentials (`store` first), then libsecret or cache;
# macOS has no generic helper.
configure_git_credentials() {
  local helpers=("") host
  if [[ $OS == "Linux" ]]; then
    [[ -f "$HOME/.git-credentials" ]] && helpers+=(store)
    if [[ -x /usr/lib/git-core/git-credential-libsecret || -x /usr/libexec/git-core/git-credential-libsecret ]]; then
      helpers+=(libsecret)
    elif [[ ! -f "$HOME/.git-credentials" ]]; then
      helpers+=('cache --timeout=3600')
      note "Note: install libsecret for persistent credential storage"
    fi
  fi
  git_local_set credential.helper "${helpers[@]}"
  note "credential.helper = $(printf '%s\n' "${helpers[@]}" | grep . | paste -sd ',' - || true)"

  # Not gh auth setup-git / glab's equivalent: those write to ~/.gitconfig,
  # which is a symlink into this repository, and record the binary's current
  # path instead of the mise shim that survives upgrades.
  if [[ -x "$MISE_SHIMS/gh" ]]; then
    for host in github.com gist.github.com; do
      git_local_set "credential.https://$host.helper" "" "!$MISE_SHIMS/gh auth git-credential"
    done
    note "credential helper for github.com gist.github.com = gh"
  fi
  if [[ -x "$MISE_SHIMS/glab" && -n "${DOTFILES_GITLAB_HOSTS:-}" ]]; then
    for host in $DOTFILES_GITLAB_HOSTS; do
      git_local_set "credential.https://$host.helper" "" "!$MISE_SHIMS/glab auth git-credential"
    done
    note "credential helper for $DOTFILES_GITLAB_HOSTS = glab"
  fi
  if [[ -n "${DOTFILES_GITHUB_USERNAME:-}" ]]; then
    git_local_set credential.https://github.com.username "$DOTFILES_GITHUB_USERNAME"
    note "credential.https://github.com.username = $DOTFILES_GITHUB_USERNAME"
  fi
}

# Sets GIT_SIGNING: true when gpg is installed and a signing key is configured
# or gpg has a secret key. Writes nothing, so --dry-run uses it too.
detect_git_signing() {
  local gpg_path
  GIT_SIGNING=false
  gpg_path="$(command -v gpg 2>/dev/null || true)"
  [[ -n "$gpg_path" ]] || return 0
  if [[ -n "${DOTFILES_GIT_SIGNINGKEY:-}" ]]; then
    GIT_SIGNING=true
  # No keyring folder means no keys; listing would create one (and write in --dry-run).
  elif [[ -d "${GNUPGHOME:-$HOME/.gnupg}" && -n "$("$gpg_path" --batch --list-secret-keys 2>/dev/null)" ]]; then
    GIT_SIGNING=true
  fi
}

# GPG: sign commits and tags only when a secret key exists, so a plain
# `git commit` works on a host without one.
configure_git_signing() {
  local gpg_path
  detect_git_signing
  gpg_path="$(command -v gpg 2>/dev/null || true)"
  if [[ -n "$gpg_path" ]]; then
    git_local_set gpg.program "$gpg_path"
    note "gpg.program = $gpg_path"
  else
    git_local_set gpg.program
  fi
  git_local_set commit.gpgsign "$GIT_SIGNING"
  git_local_set tag.gpgsign "$GIT_SIGNING"
  if $GIT_SIGNING; then
    note "commit.gpgsign = true (GPG secret key found)"
  else
    note "commit.gpgsign = false (no GPG secret key; rerun install.sh after adding one)"
  fi
}

configure_git() {
  section "Configuring Git ($OS/$ARCH, ~/.gitconfig.local)..."
  if $DRY_RUN; then
    detect_git_signing   # the VS Code step reports against the real value
    dry "Would configure credential helpers, gpg, pager and identity"
    return
  fi

  configure_git_credentials
  configure_git_signing

  # Pager: Hunk when installed, else delta, else Git's default.
  if installed hunk; then
    git_local_set core.pager "hunk pager"
  elif installed delta; then
    git_local_set core.pager delta
  else
    git_local_set core.pager
  fi
  note "core.pager = $(git config --file "$GIT_LOCAL" core.pager || echo "(git default)")"

  # Identity from the environment (never hardcoded in tracked config).
  [[ -n "${DOTFILES_GIT_NAME:-}" ]] && git_local_set user.name "$DOTFILES_GIT_NAME"
  [[ -n "${DOTFILES_GIT_EMAIL:-}" ]] && git_local_set user.email "$DOTFILES_GIT_EMAIL"
  [[ -n "${DOTFILES_GIT_SIGNINGKEY:-}" ]] && git_local_set user.signingkey "$DOTFILES_GIT_SIGNINGKEY"
  if [[ -z "$(git config user.name || true)" || -z "$(git config user.email || true)" ]]; then
    note "Note: set DOTFILES_GIT_NAME and DOTFILES_GIT_EMAIL before install.sh to configure git identity"
  else
    note "user = $(git config user.name) <$(git config user.email)>"
  fi
}
