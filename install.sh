#!/usr/bin/env bash
# install.sh - set up this machine from the dotfiles. Safe to rerun: a second
# run changes nothing. Never asks a question (sudo may ask for a password at a
# terminal). The steps live in install/*.sh.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DOTFILES/install/lib.sh"       # state, platform, helpers
source "$DOTFILES/install/links.sh"     # symlinks and local templates
source "$DOTFILES/install/packages.sh"  # brew/apt/dnf, mise tools, completions
source "$DOTFILES/install/git.sh"       # ~/.gitconfig.local
source "$DOTFILES/install/desktop.sh"   # fonts, Ghostty, Rex, VS Code
source "$DOTFILES/install/launchd.sh"   # scheduled jobs (macOS)

usage() {
  cat <<'EOF'
Usage: install.sh [--dry-run] [--yes] [--no-packages]

  --dry-run      Show what would change; write nothing
  --yes, -y      Never prompt (implied without a TTY); sudo runs with -n
  --no-packages  No sudo and no system packages: skip brew/apt/dnf, the full
                 mise install and Ghostty. Still links dotfiles, writes local
                 config, installs fonts and the mise command-line clients
                 (dotfiles-clis.toml) user-level, unless the host manages the
                 global mise config
  --help, -h     Show this help
EOF
}

for arg in "$@"; do
  case $arg in
    --dry-run)     DRY_RUN=true ;;
    --yes|-y)      ASSUME_YES=true ;;
    --no-packages) INSTALL_PACKAGES=false ;;
    --help|-h)     usage; exit 0 ;;
    *)             echo "Unknown option: $arg" >&2; usage >&2; exit 1 ;;
  esac
done

if $ASSUME_YES; then export MISE_YES=1 HOMEBREW_NO_ENV_HINTS=1 NONINTERACTIVE=1; fi
MISE_MANAGED=false
if mise_config_managed; then MISE_MANAGED=true; fi

echo "Dotfiles installer"
echo "  Source:   $DOTFILES"
echo "  Target:   $HOME"
echo "  Platform: $OS/$ARCH"
if $DRY_RUN; then echo "  Mode:     DRY RUN"; fi
if $ASSUME_YES; then echo "  Prompts:  none (non-interactive)"; fi
if ! $INSTALL_PACKAGES; then echo "  Packages: skipped (--no-packages)"; fi
if $MISE_MANAGED; then echo "  mise:     global config is host-managed (config.toml + mise.lock); left as is"; fi

if $INSTALL_PACKAGES; then install_system_packages; fi
link_dotfiles                # mise reads the linked config next
install_launch_agents        # after the links: jobs run ~/.local/bin commands
install_mise_tools
configure_git                # after the tools: the pager and gh/glab helpers
install_linux_desktop
install_macos_desktop        # Rex (pinned DMG)
setup_vscode                 # after git: commit signing follows GPG
generate_completions
copy_templates

echo ""
echo "Done!"
echo "  Linked:    $LINKED"
echo "  Skipped:   $SKIPPED (already correct)"
if [[ $BACKED_UP -gt 0 ]]; then echo "  Backed up: $BACKED_UP files -> $BACKUP_DIR"; fi
if [[ ${#FAILED[@]} -gt 0 ]]; then echo "  Failed:    ${FAILED[*]}" >&2; fi

if ! $ASSUME_YES; then
  cat <<'EOF'

Next steps:
  vim ~/.bash_local    # machine config; DOTFILES_GITLAB_HOSTS for glab
  secret init --recovery AGE_RECIPIENT   # credentials vault (or --no-recovery); then: secret set GROUP NAME
  export DOTFILES_GIT_NAME='Your Name' DOTFILES_GIT_EMAIL='you@example.com'
  ./install.sh         # apply machine-local git identity
  gh auth login        # authenticate GitHub CLI
EOF
fi

[[ ${#FAILED[@]} -eq 0 ]]
