# install/desktop.sh - fonts, Ghostty (Linux), Rex (macOS) and VS Code; all user-level
# shellcheck shell=bash
#
# macOS gets the fonts and Ghostty from Brewfile casks. On Linux these are
# direct downloads, pinned and checked against GitHub's published digests.
# Rex has no Homebrew cask: a pinned DMG, checked against the SHA-256 recorded
# here, its Developer ID team and notarization before it is copied.

NERD_FONT_VERSION="v3.5.1"
# "name sha256" of <name>.tar.xz at NERD_FONT_VERSION. Iosevka for VS Code,
# IosevkaTerm for Ghostty.
NERD_FONTS=(
  "Iosevka 3b94ea1dc3955756762f977b7677bca671947dd56bc755a6f8465a8e83b5f257"
  "IosevkaTerm 054a4a369cdcc5d57e9bc91ea56dfefd66c71c253dcb0c0d7b72c0810373da26"
)
# pkgforge-dev's AppImage of the upstream release (its CI verifies upstream's
# minisign on the source; the Ghostty project ships no Linux binaries).
GHOSTTY_VERSION="1.4.0"
GHOSTTY_SHA256_X86_64="50ad4f8b54a01e7d41426e7d12ffae9c88aa1c516ac140755e2bca596e1d2ae6"
GHOSTTY_SHA256_AARCH64="932e21c671c215e6140633027acb4e8705cef3377d335202211c32d88b5bf506"

# Each family in ~/.local/share/fonts/<name>NerdFont with its four base
# styles (the archive holds ~80 more weights, ~1 GB unpacked). A .sha256
# marker records the installed archive, so a rerun downloads nothing.
# Archives go to ~/.cache, never /tmp (a small RAM disk on some hosts).
install_nerd_fonts() {
  local entry name sha dir cache archive style members
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
  for entry in "${NERD_FONTS[@]}"; do
    read -r name sha <<<"$entry"
    dir="$HOME/.local/share/fonts/${name}NerdFont"
    [[ -f "$dir/.sha256" && "$(cat "$dir/.sha256")" == "$sha" ]] && continue
    if $DRY_RUN; then
      dry "Would install ${name} Nerd Font ${NERD_FONT_VERSION} into ~/${dir#"$HOME"/}"
      continue
    fi
    note "Installing ${name} Nerd Font ${NERD_FONT_VERSION}..."
    mkdir -p "$cache" "$dir"
    archive="$cache/${name}-${NERD_FONT_VERSION}.tar.xz"
    curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/download/${NERD_FONT_VERSION}/${name}.tar.xz" -o "$archive"
    verify_sha256 "$archive" "$sha" || { rm -f "$archive"; return 1; }
    members=(LICENSE.md)
    for style in Regular Bold Italic BoldItalic; do
      members+=("${name}NerdFont-${style}.ttf")
    done
    tar -xJf "$archive" -C "$dir" "${members[@]}"
    rm -f "$archive"
    printf '%s\n' "$sha" > "$dir/.sha256"
    if installed fc-cache; then fc-cache -f "$dir"; fi
  done
}

# The pinned AppImage in ~/.local/opt/ghostty, linked as ~/.local/bin/ghostty,
# with a desktop entry. Skipped when a distribution package provides ghostty.
install_ghostty() {
  local arch sha dir image
  if installed ghostty && [[ "$(command -v ghostty)" != "$HOME/.local/bin/ghostty" ]]; then
    return 0
  fi
  case $ARCH in
    x86_64)        arch=x86_64;  sha="$GHOSTTY_SHA256_X86_64" ;;
    aarch64|arm64) arch=aarch64; sha="$GHOSTTY_SHA256_AARCH64" ;;
    *) note "Unsupported arch for Ghostty: $ARCH"; return 0 ;;
  esac
  dir="$HOME/.local/opt/ghostty"
  image="$dir/Ghostty-${GHOSTTY_VERSION}-${arch}.AppImage"
  if $DRY_RUN; then
    [[ -x "$image" ]] || dry "Would install Ghostty ${GHOSTTY_VERSION} into ~/${dir#"$HOME"/}"
    return 0
  fi
  if [[ ! -x "$image" ]] || ! verify_sha256 "$image" "$sha" 2>/dev/null; then
    note "Installing Ghostty ${GHOSTTY_VERSION} (AppImage)..."
    mkdir -p "$dir"
    curl -fsSL "https://github.com/pkgforge-dev/ghostty-appimage/releases/download/v${GHOSTTY_VERSION}/Ghostty-${GHOSTTY_VERSION}-${arch}.AppImage" \
      -o "$image.part"
    verify_sha256 "$image.part" "$sha" || { rm -f "$image.part"; return 1; }
    chmod 755 "$image.part"
    mv "$image.part" "$image"
  fi
  mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
  if [[ "$(readlink "$HOME/.local/bin/ghostty" 2>/dev/null)" != "$image" ]]; then
    ln -sfn "$image" "$HOME/.local/bin/ghostty"
  fi
  write_if_changed "$HOME/.local/share/applications/com.mitchellh.ghostty.desktop" "[Desktop Entry]
Type=Application
Name=Ghostty
Comment=A terminal emulator
Exec=$HOME/.local/bin/ghostty
Icon=utilities-terminal
Terminal=false
Categories=System;TerminalEmulator;
StartupWMClass=com.mitchellh.ghostty"
}

# Rex terminal (Apple silicon only; the app updates itself afterwards with Sparkle,
# so an existing Rex.app is never replaced). The vendor publishes no checksum:
# REX_SHA256 was recorded from the download and REX_TEAM_ID is checked as well.
REX_VERSION="1.0.1-2422"
REX_SHA256="43cc306e1836530c28ac8959881416aa0390c8d16f54afc84f27449e1fb4099d"
REX_TEAM_ID="AG92C3PT77"   # Superlogical, Inc.

install_rex() {
  local apps="/Applications" dmg mnt
  [[ -w "$apps" ]] || apps="$HOME/Applications"
  [[ -d /Applications/Rex.app || -d "$HOME/Applications/Rex.app" ]] && return 0
  [[ $ARCH == arm64 ]] || { note "Rex: Apple silicon only; skipped"; return 0; }
  if $DRY_RUN; then
    dry "Would install Rex ${REX_VERSION} into $apps"
    return 0
  fi
  note "Installing Rex ${REX_VERSION}..."
  mkdir -p "$HOME/.cache/dotfiles" "$apps"
  dmg="$HOME/.cache/dotfiles/Rex-${REX_VERSION}.dmg"
  curl -fsSL "https://blob.superlogical.com/public/rex-app/snapshot-arm64/Rex-${REX_VERSION}.dmg" -o "$dmg"
  verify_sha256 "$dmg" "$REX_SHA256" || { rm -f "$dmg"; return 1; }
  mnt="$(mktemp -d)"
  hdiutil attach -quiet -nobrowse -readonly -noautoopen -mountpoint "$mnt" "$dmg"
  local rc=0
  # Signed by the pinned Developer ID team, and notarized (Gatekeeper accepts it).
  if codesign --verify --deep --strict \
      --test-requirement="=anchor apple generic and certificate leaf[subject.OU] = \"$REX_TEAM_ID\"" \
      "$mnt/Rex.app" 2>/dev/null &&
    spctl --assess --type execute "$mnt/Rex.app" 2>/dev/null; then
    ditto "$mnt/Rex.app" "$apps/Rex.app" || rc=$?
  else
    echo "  Rex: signature or notarization check failed; not installed" >&2
    rc=1
  fi
  hdiutil detach -quiet "$mnt" || true
  rmdir "$mnt" 2>/dev/null || true
  rm -f "$dmg"
  return "$rc"
}

install_macos_desktop() {
  [[ $OS == Darwin ]] || return 0
  section "Installing Rex..."
  $INSTALL_PACKAGES && optional rex install_rex
  return 0
}

install_linux_desktop() {
  [[ $OS == Linux ]] || return 0
  section "Installing fonts and Ghostty (user-level)..."
  optional fonts install_nerd_fonts
  $INSTALL_PACKAGES && optional ghostty install_ghostty
  return 0
}

# DOTFILES_VSCODE_USER_DIR / DOTFILES_VSCODE_EXTENSIONS_DIR redirect both
# (tests).
vscode_user_dir() {
  if [[ -n "${DOTFILES_VSCODE_USER_DIR:-}" ]]; then
    echo "$DOTFILES_VSCODE_USER_DIR"
  elif [[ $OS == Darwin ]]; then
    echo "$HOME/Library/Application Support/Code/User"
  else
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/Code/User"
  fi
}

# Merge vscode/settings.json (plus the platform's external terminal and the
# commit-signing choice) into the user settings, keeping every other key and
# comment, then install the missing extensions from vscode/extensions.txt.
configure_vscode() {
  local settings terminal_key ext_args=() have id merge
  settings="$(vscode_user_dir)/settings.json"
  case $OS in
    Darwin) terminal_key='terminal.external.osxExec="Ghostty.app"' ;;
    *)      terminal_key='terminal.external.linuxExec="ghostty"' ;;
  esac
  if ! installed python3; then
    echo "  python3 not found — cannot merge VS Code settings" >&2
    return 1
  fi

  note "Settings: ${settings/#"$HOME"/~}"
  merge=(python3 -I "$DOTFILES/vscode/merge-settings.py" "$settings" "$DOTFILES/vscode/settings.json"
         "$terminal_key" "git.enableCommitSigning=$GIT_SIGNING")
  if $DRY_RUN; then
    "${merge[@]}" --dry-run | sed 's/^/    /'
    dry "Would install missing extensions from vscode/extensions.txt"
    return 0
  fi
  "${merge[@]}" | sed 's/^/    /'

  [[ -n "${DOTFILES_VSCODE_EXTENSIONS_DIR:-}" ]] && ext_args=(--extensions-dir "$DOTFILES_VSCODE_EXTENSIONS_DIR")
  # NODE_NO_WARNINGS: the code CLI prints Node deprecation warnings.
  have="$(NODE_NO_WARNINGS=1 code ${ext_args[@]+"${ext_args[@]}"} --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  while read -r id; do
    id="${id%%#*}"; id="${id//[[:space:]]/}"
    [[ -z "$id" ]] && continue
    grep -qxF "$(tr '[:upper:]' '[:lower:]' <<<"$id")" <<<"$have" && continue
    note "Installing extension $id"
    NODE_NO_WARNINGS=1 code ${ext_args[@]+"${ext_args[@]}"} --install-extension "$id" >/dev/null
  done < "$DOTFILES/vscode/extensions.txt"
}

setup_vscode() {
  section "Configuring VS Code..."
  if installed code; then
    optional "VS Code" configure_vscode
  else
    note "Skipping — code not on PATH"
  fi
}
