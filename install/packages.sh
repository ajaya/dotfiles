# install/packages.sh - system packages, mise and the tools it manages
# shellcheck shell=bash
#
# Who installs what:
#   macOS   Brewfile (brew bundle)
#   Linux   apt/dnf for the base packages below; nothing else needs sudo
#   both    mise: .config/mise/config.toml (languages, shell tools) and
#           .config/mise/conf.d/dotfiles-clis.toml (CLIs; Linux-only entries
#           cover what macOS gets from the Brewfile)

# Pinned mise bootstrap for Linux (macOS: Brewfile). Never "latest".
MISE_VERSION="2026.10.25"

# Base packages: "package[|alternative...]:command". Skipped when the command
# is already on PATH (a host-provisioned tool keeps its version), when it is
# installed, or when no enabled repository offers it (EL10 drops some names;
# EPEL may be absent). The first available alternative wins.
APT_PACKAGES=(
  bash:bash bash-completion:- git:git git-lfs:git-lfs gnupg:gpg vim:vim htop:htop
  tmux:tmux tree:tree wget:wget fzf:fzf fd-find:fd curl:curl bat:bat ripgrep:rg jq:jq yq:yq
  default-mysql-client:mysql postgresql-client:psql git-delta:delta
)
DNF_PACKAGES=(
  bash:bash bash-completion:- git:git git-lfs:git-lfs gnupg2:gpg vim-enhanced:vim
  htop:htop tmux:tmux tree:tree wget:wget fzf:fzf fd-find:fd curl:curl bat:bat ripgrep:rg
  jq:jq yq:yq "mysql|mysql8.4:mysql" postgresql:psql git-delta:delta
)

PKG_MGR=""
if [[ $OS == "Linux" ]]; then
  if installed dnf; then PKG_MGR=dnf; elif installed apt-get; then PKG_MGR=apt; fi
fi

pkg_installed() {
  case $PKG_MGR in
    apt) [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == *"install ok installed"* ]] ;;
    dnf) rpm -q --whatprovides "$1" &>/dev/null ;;
  esac
}

pkg_available() {
  case $PKG_MGR in
    apt) [[ -n "$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ && $2 != "(none)" { print $2 }')" ]] ;;
    dnf) [[ -n "$(dnf -q repoquery --available --latest-limit 1 "$1" 2>/dev/null)" ]] ;;
  esac
}

# Prints the packages to install, one per line; skip notes go to stderr.
missing_packages() {
  local entry names cmd name chosen
  for entry in "$@"; do
    names="${entry%%:*}" cmd="${entry##*:}" chosen=""
    if [[ "$cmd" != "-" ]] && installed "$cmd"; then continue; fi
    for name in ${names//|/ }; do
      pkg_installed "$name" && { chosen="-"; break; }
    done
    [[ "$chosen" == "-" ]] && continue
    for name in ${names//|/ }; do
      pkg_available "$name" && { chosen="$name"; break; }
    done
    if [[ -n "$chosen" ]]; then
      echo "$chosen"
    else
      echo "  Skipping ${names//|/ or } — not in any enabled repository" >&2
    fi
  done
}

install_linux_packages() {
  local packages=() line
  if [[ -z "$PKG_MGR" ]]; then
    note "No supported package manager (need apt or dnf); skipping"
    return
  fi
  if [[ $PKG_MGR == apt ]]; then
    run_sudo apt-get update -qq
    while IFS= read -r line; do packages+=("$line"); done < <(missing_packages "${APT_PACKAGES[@]}")
  else
    while IFS= read -r line; do packages+=("$line"); done < <(missing_packages "${DNF_PACKAGES[@]}")
  fi
  if [[ ${#packages[@]} -eq 0 ]]; then
    note "All base packages present"
  elif [[ $PKG_MGR == apt ]]; then
    note "Installing: ${packages[*]}"
    run_sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${packages[@]}"
  else
    note "Installing: ${packages[*]}"
    run_sudo dnf install -y -q "${packages[@]}"
  fi

  # Debian/Ubuntu name fd and bat differently.
  local pair
  for pair in fdfind:fd batcat:bat; do
    if installed "${pair%%:*}" && ! installed "${pair##*:}"; then
      mkdir -p "$HOME/.local/bin"
      ln -sf "$(command -v "${pair%%:*}")" "$HOME/.local/bin/${pair##*:}"
      note "Linked ${pair%%:*} -> ${pair##*:}"
    fi
  done
}

# Trust all taps declared in the Brewfile (Homebrew 7+ requires trusting taps
# before installing casks from them).
trust_brewfile_taps() {
  brew trust --help >/dev/null 2>&1 || return 0
  local tap
  while IFS= read -r tap; do
    [[ -n "$tap" ]] || continue
    brew trust "$tap" >/dev/null 2>&1 || note "Could not trust tap $tap"
  done < <(sed -n -E 's/^[[:space:]]*tap[[:space:]]+["'\'']([^"'\'']+)["'\''].*/\1/p' "$DOTFILES/Brewfile")
}

# brew bundle on the Brewfile, skipping the entries already installed by other
# means (a standalone mise, the Ollama app) through brew bundle's own
# HOMEBREW_BUNDLE_BREW_SKIP / _CASK_SKIP; install/brew-skip.py finds them.
install_brewfile() {
  local rc=0 kind name brew_skip="${HOMEBREW_BUNDLE_BREW_SKIP:-}" cask_skip="${HOMEBREW_BUNDLE_CASK_SKIP:-}"
  trust_brewfile_taps
  while read -r kind name; do
    case "$kind" in
      brew) brew_skip+=" $name" ;;
      cask) cask_skip+=" $name" ;;
    esac
  done < <(python3 -I "$DOTFILES/install/brew-skip.py" "$DOTFILES/Brewfile")
  HOMEBREW_BUNDLE_BREW_SKIP="${brew_skip# }" HOMEBREW_BUNDLE_CASK_SKIP="${cask_skip# }" \
    brew bundle --file="$DOTFILES/Brewfile" || rc=$?
  [[ $rc -eq 0 ]] || return "$rc"
  # Your own packages: Homebrew's global Brewfile (~/.homebrew/Brewfile or
  # ~/.Brewfile; brew bundle add --global NAME). brew finds it; nothing
  # happens without one.
  if brew bundle list --global --all >/dev/null 2>&1; then
    note "Installing your global Brewfile (brew bundle --global)..."
    brew bundle --global
  fi
}

install_system_packages() {
  section "Installing system packages..."
  if $DRY_RUN; then
    dry "Would install packages ($([[ $OS == Darwin ]] && echo "brew bundle: the Brewfile, skipping what is installed by other means, then your global Brewfile" || echo "${PKG_MGR:-none}"))"
  elif [[ $OS == Darwin ]]; then
    if installed brew; then
      install_brewfile
    else
      note "Homebrew not found; skipping the Brewfile"
    fi
  else
    install_linux_packages   # a failure here is fatal
  fi
}

# mise itself on Linux: the pinned release, checked against its SHASUMS256.
install_mise() {
  installed mise && return
  local arch artifact base tmp expected
  case $ARCH in
    x86_64)        arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) note "Unsupported arch for mise: $ARCH"; return 1 ;;
  esac
  note "Installing mise $MISE_VERSION..."
  artifact="mise-v${MISE_VERSION}-linux-${arch}"
  base="https://github.com/jdx/mise/releases/download/v${MISE_VERSION}"
  tmp="$(mktemp -d)"
  curl -fsSL "$base/$artifact" -o "$tmp/mise"
  expected="$(curl -fsSL "$base/SHASUMS256.txt" | awk -v n="$artifact" '$2 == n || $2 == "./" n { print $1; exit }')"
  [[ -n "$expected" ]] || { echo "  No checksum entry for $artifact" >&2; rm -rf "$tmp"; return 1; }
  verify_sha256 "$tmp/mise" "$expected" || { rm -rf "$tmp"; return 1; }
  mkdir -p "$HOME/.local/bin"
  install -m 755 "$tmp/mise" "$HOME/.local/bin/mise"
  rm -rf "$tmp"
}

# The tools in dotfiles-clis.toml that apply to this OS, preceded by node and
# aube from the global config (mise needs the npm backend's dependencies
# installed first). Entries with os = ["linux"] are skipped on macOS.
# Named explicitly because --no-packages installs only these clients, not
# everything the global config lists.
cli_tools() {
  local want=macos
  [[ $OS == Linux ]] && want=linux
  echo node
  echo aube
  awk -v want="$want" '
    /^\[/ { in_tools = ($0 == "[tools]"); next }
    in_tools && /^[^#[:space:]]/ {
      if ($0 ~ /os = \[/ && $0 !~ "\"" want "\"") next
      name = $1; gsub(/"/, "", name); print name
    }' "$DOTFILES/.config/mise/conf.d/dotfiles-clis.toml"
}

# mise install, from HOME so only the global config (and conf.d) decides
# versions. With packages: everything in the global config. Always: the CLIs
# (user-level, no sudo, also with --no-packages). A host-managed mise config
# provides its own tools and is left alone.
install_mise_tools() {
  local tools=() line
  section "Installing mise tools (user-level)..."
  if $MISE_MANAGED; then
    note "Skipping — the host-managed mise config provides them"
    return
  fi
  while IFS= read -r line; do tools+=("$line"); done < <(cli_tools)   # not mapfile: macOS bash 3.2
  if $DRY_RUN; then
    $INSTALL_PACKAGES && dry "Would run: mise install"
    dry "Would run: mise install ${tools[*]}"
    return
  fi
  [[ $OS == Linux ]] && ! installed mise && optional mise install_mise
  if ! installed mise; then
    echo "  FAILED: mise unavailable" >&2
    FAILED+=("mise tools")
    return
  fi
  if $INSTALL_PACKAGES; then
    # shellcheck disable=SC2016  # expanded by the inner bash
    optional "mise install" bash -c 'cd "$HOME" && mise install --yes'
  fi
  # shellcheck disable=SC2016  # expanded by the inner bash
  optional "command-line clients" bash -c 'cd "$HOME" && mise install --yes "$@"' _ "${tools[@]}"
}

# Bash completion files for gh, glab and mise, in bash-completion's
# own user folder: it loads a command's file the first time you complete it.
# Files earlier versions wrote to ~/.local/etc/bash_completion.d are removed.
generate_completions() {
  local dir="${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions" cfg tool comp
  local old="$HOME/.local/etc/bash_completion.d"
  section "Generating bash completions..."
  if $DRY_RUN; then
    dry "Would write completion files under ~/${dir#"$HOME"/}"
    return
  fi
  mkdir -p "$dir"
  for tool in glab gh; do
    [[ -f "$old/$tool.bash" ]] && rm -f "$old/$tool.bash" && note "removed old ~/.local/etc/bash_completion.d/$tool.bash"
  done
  # glab and gh write their config on any run; point them at a scratch dir.
  cfg="$(mktemp -d)"
  for tool in glab gh; do
    installed "$tool" || continue
    comp="$(GLAB_CONFIG_DIR="$cfg" GH_CONFIG_DIR="$cfg" "$tool" completion -s bash 2>/dev/null || true)"
    if [[ "$comp" == *complete* ]]; then
      write_if_changed "$dir/$tool" "$comp"
      note "$tool"
    fi
  done
  rm -rf "$cfg"
  # mise installs its own into the same folder.
  if installed mise && mise completion bash --install >/dev/null 2>&1; then
    note "mise"
  fi
}
