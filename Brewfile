# ~/dev/dotfiles/Brewfile
# macOS: brew bundle --file=~/dev/dotfiles/Brewfile
# Linux: packages are handled by install.sh (apt/dnf + release binaries)
#
# Project toolchains (ruby, node, python, terraform, ...) come from each
# repository's mise.toml, not from here; sops and age are installed from this
# file. The global npm CLIs live in .config/mise/config.toml; gh, glab,
# jira-cli, confluence-cli and the AWS CLI in .config/mise/conf.d/dotfiles-clis.toml
# (pinned, same on every platform).

tap "docker/tap"
tap "modem-dev/tap"
tap "instantclienttap/instantclient"
tap "oven-sh/bun"

# Shell & prompt
brew "bash"
brew "bash-completion@2"
brew "fzf"
brew "mise"

# Git
brew "git"
brew "git-delta"
brew "git-lfs"
brew "gnupg"
brew "pinentry-mac"   # gpg passphrase prompt (commit signing)
brew "modem-dev/tap/hunk"

# Directory environment
brew "direnv"

# Editors
brew "vim"

# Terminal tools
brew "asitop" if Hardware::CPU.arm?   # Apple silicon CPU/GPU monitor
brew "bat"
brew "dtop"
brew "dust"
brew "eza"
brew "fd"
brew "htop"
brew "jq"
brew "procs"
brew "ripgrep"
brew "rsync"
brew "rtk"
brew "smug"
brew "tealdeer"
brew "tmux"
brew "tree"
brew "watch"
brew "wget"
brew "yq"

# App development: Docker via Colima or Docker Sandboxes (sbx), database clients
brew "colima"
brew "ctop"           # container monitor
brew "docker"
brew "docker-buildx"
brew "docker-compose"
cask "docker/tap/sbx" if Hardware::CPU.arm?
brew "overmind"       # Procfile process manager (tmux)
brew "docker-credential-helper"   # registry logins in the macOS keychain (~/.docker/config.json credsStore: osxkeychain)
brew "sops"
brew "age"            # encryption for sops and bin/secret
brew "age-plugin-se"  # age keys in the Secure Enclave (Touch ID), for bin/secret
brew "gitleaks"       # secret scan on commit and push (bin/git-secret-scan)
brew "libpq"
brew "mysql-client"
if Hardware::CPU.arm?
  brew "instantclienttap/instantclient/instantclient-arm64-basic"
  brew "instantclienttap/instantclient/instantclient-arm64-sqlplus"
else
  brew "instantclienttap/instantclient/instantclient-basic"
  brew "instantclienttap/instantclient/instantclient-sqlplus"
end
brew "uv"

# Personal tools
brew "go"
brew "oven-sh/bun/bun"
brew "iperf3"
brew "jpeg-xl"
brew "lima"
brew "mole"
brew "nmap"
brew "ollama"
brew "openapi-generator"

# Image & PDF compression
brew "jpegoptim"
brew "pngquant"
brew "oxipng"
brew "ghostscript"
brew "img2pdf"
brew "qpdf"

# Fonts
cask "font-iosevka-nerd-font"
cask "font-iosevka-term-nerd-font"
cask "font-jetbrains-mono-nerd-font"

# Terminal emulator (macOS only)
cask "ghostty"

# AI coding agents
cask "claude-code"
cask "codex"
cask "copilot-cli"
cask "antigravity-cli"   # agy
