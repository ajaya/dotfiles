# Changelog

All notable changes to these dotfiles are documented here.

## Unreleased

- Added `docker/tap` (`docker/tap/sbx` on Apple silicon) and `docker-buildx` to `Brewfile`, updated
  `install/packages.sh` to automatically trust taps declared in `Brewfile`, and added `bin/sbx-setup` to bootstrap
  Docker Sandboxes (`sbx`) settings, policy, managed SSH, and optional named shell sandbox + Docker SSH context.
- `agent-user-setup` closes your home folder plus the folders in `AGENT_PRIVATE_DIRS` (validated: existing, yours,
  not a system folder) instead of a fixed `/opt/apps`; `--dirs` lists them. The agent setup stays opt-in: a test
  fails if `install.sh` ever runs it.
- Atuin 18.29.0. Commands that carry a secret are no longer saved to history, so they are never synced: literal
  `NAME=secret` values, secret flags, HTTP credentials, passwords in URLs, key material, and anything typed in `~/.ssh`,
  `~/.gnupg`, `~/.aws` or `~/.secrets.d`. AI conversations are never recorded.
- Atuin: Up shows only this terminal's commands. Ctrl-R searches everything, then this repository, directory, terminal
  and machine, and shows exit codes. A command that starts with a space no longer stays in `~/.bash_history`.

No release is tagged yet: this is the net change from the first version of the repository to now.

### Install

- `install.sh` is a short entry point; its steps are in `install/` (`lib`, `links`, `packages`, `git`, `desktop`,
  `launchd`). Options: `--dry-run`, `--yes`/`-y` (ask no questions; implied without a terminal, with `sudo -n`) and
  `--no-packages` (no `sudo` and no system packages; links, Git config, templates, completions, launchd jobs,
  fonts, VS Code and the command-line clients still run). A second run changes nothing and the exit status
  reports a failed step. It runs under the bash 3.2 a new Mac ships.
- Existing regular files are copied to `~/.dotfiles-backup-<timestamp>/` with their paths before they are linked over.
- Provisioned hosts: `.bashrc` loads `/etc/bashrc` (Linux) and `~/.bash.eba` when present, and sets up each tool
  once; a host-managed mise config (regular `config.toml` with `mise.lock` beside it) is left alone; a tool already
  on PATH is not replaced. See [docs/install.md](docs/install.md#provisioned-hosts).
- macOS: `brew bundle` skips Brewfile entries already installed by other means (a standalone mise, the Ollama app)
  through `HOMEBREW_BUNDLE_BREW_SKIP` and `HOMEBREW_BUNDLE_CASK_SKIP`, then runs `brew bundle --global` when you
  have a global Brewfile. Rex is installed from a pinned DMG after a SHA-256, code requirement and notarization check.
- Linux: base packages through apt or dnf (no repository added); everything else through mise, pinned and
  checksum-verified: no `curl | sh`, no hand-written downloads except the mise bootstrap, the Nerd Fonts, the
  Ghostty AppImage and the Rex DMG.
- Two launchd jobs on macOS (agent transcript scrub 03:30, rotation reminder 09:00), loaded only for the account's
  real home folder.
- Generated completions (gh, glab, mise) go to `~/.local/share/bash-completion/completions` and load on first use.
- `~/.local/bin` is on PATH in every bash.

### Shell

- Startup order: mise, direnv, starship, bash-completion, zoxide, fzf (`fzf --bash`, older files as a fallback),
  atuin (plain `atuin init bash`), aws completion. History settings moved from `.bash_profile` to `.bashrc`.
- `.bash_profile` loads the old `~/.secrets` only on a machine without a vault, and says so; it sets a UTF-8
  `LANG` default and sets `GPG_TTY` only with a terminal.
- Atuin: the sync server is `sync_address` in its config (`ATUIN_SYNC_ADDRESS` overrides it); `history_filter` drops commands with
  GitLab tokens, bearer headers, `--password` and `--totp`.
- `pdfunlock` passes the PDF password to `qpdf` through a 0600 file, not the command line.
- `agy` and the other agents start through `agent-run`.
- Ghostty: font size 11, `ssh-env` and `ssh-terminfo` shell-integration features. Starship: the `custom.jira` module is gone.
- direnv trusts `.envrc` files under the prefixes in `.config/direnv/direnv.toml`; the repository's own `.envrc`
  puts its `bin/` first on PATH and reports missing check tools.

### Git

- HTTPS credentials come from `gh` (`github.com`, `gist.github.com`) and `glab` (the hosts in
  `DOTFILES_GITLAB_HOSTS`) as per-host helpers in `~/.gitconfig.local`, called through mise's shims. On Linux an
  existing `~/.git-credentials` keeps working (`store` first). Git Credential Manager is not used.
- Signing (`commit.gpgsign`, `tag.gpgsign`) and the pager (`hunk pager`, else `delta`, else Git's default) are
  set per machine in `~/.gitconfig.local`: rerun `install.sh` after adding a GPG key or Hunk.
  `DOTFILES_GIT_SIGNINGKEY` sets the signing key.
- Git's built-in `vscode` diff and merge tool; `ci` is plain `commit`; `nuke` resets to `@{upstream}`.
- `git-secret-scan` (gitleaks) runs as a config hook before every commit and push; without gitleaks it blocks
  (`SKIP_SECRET_SCAN=1` opts out for one command), and `GIT_SECRET_SCAN_GITLEAKS` pins the binary.

### Tools

- The command-line clients (gh, glab, jira, confluence, aws) are defined once in
  `.config/mise/conf.d/dotfiles-clis.toml` and installed through mise on every platform. Its `os = ["linux"]`
  entries replace the Brewfile tools on Linux and include Claude Code, Codex and Hunk as `aqua:` release binaries.
  `pi` is an `aqua:` binary on every platform. The global npm CLIs (`bw`, `gws`, `pinchtab`, `tmux-ide`) are mise
  `npm:` tools; mise itself has Tab completion.
- Versions in `.config/mise/config.toml` follow a provisioned host's pins; tools are pinned instead of `latest`.
- Brewfile: Colima, Docker with Compose, Oracle Instant Client, uv, rsync, watch, overmind, tree, dust, ctop, asitop,
  pinentry-mac, direnv, age, age-plugin-se, gitleaks, Antigravity CLI and the JetBrains Mono, Iosevka and
  Iosevka Term Nerd Fonts. lazygit and lazydocker come from mise only.
- Linux fonts (Iosevka, IosevkaTerm Nerd Fonts) and the Ghostty AppImage are user-level and digest-checked.
- VS Code: `vscode/settings.json` and `vscode/extensions.txt` are merged into the user settings (comments and other
  keys kept, host-owned keys never written) and missing extensions are installed when `code` is on PATH.

### Credentials and agents

- `secret`: an encrypted vault in `~/.secrets.d` (sops dotenv files, age keys, the Secure Enclave on macOS);
  `secret run GROUP -- cmd` gives a command its values; `secret unlock` holds groups in memory through `secretd`
  until a time limit or screen lock. `SECRET_WRAP` wraps chosen tools.
- `agent-run` starts AI agents without credential-like variables. `agent-transcript-scrub` redacts secrets in agent
  transcripts nightly.
- Unattended agents: `agent-user-setup` (separate `agent` user), `agent-egress` (pf allowlist), `secretd open` leases
  (raw tokens for `*-agent` groups, reviewed actions, standby groups approved on the phone through
  `secretd-approve-ha`) and `agent-secret`. Settings templates are in `agent/`.
- `rotate-secret` rotates vault credentials and their copies as a resumable sequence, with `status`, `due`,
  `resume`, `adopt` and a daily `remind` job. `cred-backup` copies credential files into an encrypted disk image,
  keeping every version.
- Audit fixes: `secretd` refuses a vault group that changed after unlock and refuses always-ask groups in
  `open`, cleans up its socket and refuses a foreign socket folder; Home Assistant URLs must be https
  (`HA_ALLOW_HTTP=1` to allow http); `agent-user-setup` never writes as root through paths the agent owns;
  the transcript scrub writes its copy 0600 from the start; `rotate-secret` accepts every group name `secret`
  accepts.

### Docs

- README is an overview. Detail is in `docs/install.md`, `docs/tools.md` and `docs/secrets/` (strategy,
  rotation, research); `SECURITY.md` has the installer trust model and `AGENTS.md` the checks.
- Tests: `test/` covers `secret`, `agent-run`, `secretd`, `git-secret-scan`, `rotate-secret`, `cred-backup`,
  `secretd-approve-ha`, `pdfunlock`, `brew-skip`, bash 3.2, `--dry-run` and idempotence. `cspell.json` holds the
  spelling words.
