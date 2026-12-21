# install/links.sh - symlink tracked dotfiles and seed local templates
# shellcheck shell=bash
#
# Plain symlinks, not stow or mise's dotfiles command: the links must exist
# before mise reads ~/.config/mise, and they need nothing installed first.

HOME_FILES=(
  .bash_profile .bashrc .bash_aliases
  .gitconfig .gitignore_global .vimrc .tmux.conf .irbrc
)

CONFIG_FILES=(
  .config/starship.toml
  .config/atuin/config.toml
  .config/mise/config.toml
  .config/mise/conf.d/dotfiles-clis.toml
  .config/ghostty/config
  .config/fd/ignore
  .config/direnv/direnv.toml
  .config/htop/htoprc
  .config/gh/config.yml
  .config/glab-cli/aliases.yml
  .config/git/ignore
)

# Commands linked into ~/.local/bin
BIN_FILES=(secret secretd secretd-approve-ha agent-run agent-secret agent-transcript-scrub git-secret-scan cred-backup rotate-secret sbx-setup)

# Machine-local files: created once from a template, never overwritten.
# "template destination [mode]"
TEMPLATES=(
  ".bash_local.template .bash_local"
  ".bash_functions.template .bash_functions"
  ".irbrc.local.template .irbrc.local"
)

BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
LINKED=0
SKIPPED=0
BACKED_UP=0

# Copy a regular file (not a link) aside before it is replaced.
backup() {
  local target="$1" rel
  [[ -e "$target" && ! -L "$target" ]] || return 0
  rel="${target#"$HOME"/}"
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  cp -a "$target" "$BACKUP_DIR/$rel"
  BACKED_UP=$((BACKED_UP + 1))
}

link_file() {
  local src="$1" dest="$2"
  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    SKIPPED=$((SKIPPED + 1))
    return
  fi
  LINKED=$((LINKED + 1))
  if $DRY_RUN; then
    dry "$dest -> $src"
    return
  fi
  backup "$dest"
  mkdir -p "$(dirname "$dest")"
  rm -f "$dest"
  ln -s "$src" "$dest"
}

link_dotfiles() {
  local file
  section "Linking dotfiles..."
  for file in "${HOME_FILES[@]}" "${CONFIG_FILES[@]}"; do
    if [[ $file == .config/mise/* ]] && $MISE_MANAGED; then
      note "Skipping ~/$file — host-managed (mise.lock beside it)"
      continue
    fi
    link_file "$DOTFILES/$file" "$HOME/$file"
  done
  for file in "${BIN_FILES[@]}"; do
    link_file "$DOTFILES/bin/$file" "$HOME/.local/bin/$file"
  done
}

copy_templates() {
  local entry template dest mode
  section "Setting up local config templates..."
  for entry in "${TEMPLATES[@]}"; do
    read -r template dest mode <<<"$entry"
    if [[ -f "$HOME/$dest" ]]; then
      # shellcheck disable=SC2088  # a display path
      note "~/$dest already exists, skipping"
    elif $DRY_RUN; then
      dry "Copy $template -> ~/$dest"
    else
      cp "$DOTFILES/$template" "$HOME/$dest"
      if [[ -n "$mode" ]]; then chmod "$mode" "$HOME/$dest"; fi
      note "Created ~/$dest from template"
    fi
  done
}
