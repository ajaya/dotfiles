# Installing and maintaining

How `install.sh` sets up a machine, what it does on each platform, and how to keep machines in step. The overview
is in the [README](../README.md).

## Install

```bash
git clone https://github.com/<your-username>/dotfiles.git ~/dev/dotfiles
cd ~/dev/dotfiles
./install.sh                      # install packages, symlink configs, set up templates
./install.sh --dry-run            # preview without changing anything
./install.sh --yes --no-packages  # non-interactive; no sudo, no system packages
```

| Option | Effect |
|--------|--------|
| `--dry-run` | Print what would change; write nothing |
| `--yes`, `-y` | Never prompt. Implied when stdin/stdout is not a terminal (`ssh host cmd`, Ansible, CI); `sudo` then runs as `sudo -n` and fails instead of asking for a password |
| `--no-packages` | No `sudo` and no system packages: skip brew, apt/dnf, release downloads (Ghostty included), the full `mise install` and npm installs. Still does the user-level steps: links dotfiles, configures Git, copies templates, installs the [command-line clients](#command-line-clients) through mise (unless the host manages the global mise config), the Linux [fonts](#fonts) and the [VS Code](#vs-code) settings and extensions |

The install script will:

1. **Install packages** -- `brew bundle` on macOS, skipping Brewfile entries already installed by other means (a formula whose command is on PATH outside `/bin` and `/usr/bin`, a cask whose app or command exists; `install/brew-skip.py` names each one); `apt`/`dnf`, pinned release installs, and selected npm CLI tools on Linux
2. **Symlink dotfiles** -- 18 config files linked from the repo into `~` (an existing regular file is first copied to `~/.dotfiles-backup-<timestamp>/`, keeping its path), plus the `secret` and `agent-run` commands into `~/.local/bin`
3. **Configure git** -- credential helper, GPG program, signing and pager set per machine (in `~/.gitconfig.local`)
4. **Copy templates** -- `~/.bash_local`, `~/.bash_functions`, and `~/.irbrc.local` created from templates (never overwritten)

The script is idempotent: a second run links nothing, backs up nothing, leaves
`~/.gitconfig.local` and generated completions untouched, and exits 0. It exits
non-zero when a step fails (an optional tool install failing is reported in the
summary after everything else has run).

## Command-line clients

gh, glab, jira (`ankitpokhrel/jira-cli`), confluence (`pchuri/confluence-cli`)
and aws (AWS CLI v2) come from `.config/mise/conf.d/dotfiles-clis.toml`, linked
to `~/.config/mise/conf.d/`, with pinned versions on every platform. The
installer runs `mise install` for exactly these tools, user-level and without
`sudo`, also with `--no-packages`; mise's shims and activated paths put them
ahead of any Homebrew or distro copy. Versions: aws-cli 2.41.1, jira-cli 1.7.0
and glab 1.131.0 as EBA's host tool lock pins them; gh 2.105.0 and
confluence-cli 2.31.2 (latest when pinned).

On a host whose provisioning owns the global mise config (a regular
`~/.config/mise/config.toml` with `mise.lock` beside it), the file is **not**
linked and nothing is installed: that host's locked `mise install` reads every
`conf.d/*.toml` and would refuse tools its lock does not pin, so the host's own
lock provides the clients. There `--no-packages` is links and local config only.

## VS Code

When `code` is on PATH (also with `--no-packages`), the installer merges
`vscode/settings.json` into the user settings file (macOS
`~/Library/Application Support/Code/User/settings.json`, Linux
`~/.config/Code/User/settings.json`) and installs the extensions in
`vscode/extensions.txt` that are missing.

- **Merge, never replace.** Only the tracked keys are written, plus
  `terminal.external.osxExec` (`Ghostty.app`) or `terminal.external.linuxExec`
  (`ghostty`) and `git.enableCommitSigning` (true only when GPG has a secret
  key, as for Git). Every other key and every comment stays; a key whose value
  already matches is not touched, so a rerun writes nothing. The file may be
  JSONC (comments, trailing commas).
- **Keys other provisioning owns** are never written: `rubyLsp.rubyVersionManager`,
  `hadolint.hadolintPath`, `ansible.python.interpreterPath`,
  `settingsSync.ignoredSettings` (EBA's Ansible merges them on its machines).
- **Not tracked on purpose:** machine paths, Ruby formatter settings (Ruby LSP
  formats Ruby), personal connections, Copilot/chat/MCP keys, `yaml.schemas`,
  and `claudeCode.allowDangerouslySkipPermissions` (add it yourself).
- Family-baseline extensions are not listed: EBA's repositories recommend them.

## Fonts

macOS: the Brewfile casks (Iosevka, Iosevka Term, JetBrains Mono Nerd Fonts).
Linux (also with `--no-packages`, no `sudo`): Iosevka Nerd Font (VS Code) and
IosevkaTerm Nerd Font (Ghostty), Nerd Fonts v3.5.1, in
`~/.local/share/fonts/<name>NerdFont/` with their four base styles (Regular,
Bold, Italic, Bold Italic; the archives' other weights would take ~1 GB), then
`fc-cache`. Archives are checked against GitHub's published SHA-256 digests,
downloaded into `~/.cache/dotfiles` and removed after unpacking; a `.sha256`
marker makes reruns download nothing.

## Ghostty

macOS: the Brewfile cask. Linux (package path only, not `--no-packages`):
Ghostty has no official Linux package, Flathub app or EPEL package, so the
installer puts the pinned AppImage from
[pkgforge-dev/ghostty-appimage](https://github.com/pkgforge-dev/ghostty-appimage)
(1.4.0, checked against GitHub's SHA-256 digest; its CI verifies upstream's
minisign on the source) in `~/.local/opt/ghostty`, links `~/.local/bin/ghostty`
and adds a desktop entry. It is skipped when a `ghostty` package is installed.
`.config/ghostty/config` turns on `ssh-terminfo` and `ssh-env`, so Ghostty
installs its terminfo on hosts it SSHes to.

## Rex

macOS on Apple silicon (package path only, not `--no-packages`): Rex has no Homebrew cask, so the installer
downloads the pinned DMG (1.0.1, build 2422) into `~/.cache/dotfiles`, checks its SHA-256 and its Developer ID
team, copies `Rex.app` into `/Applications` (or `~/Applications` when that is not writable) and deletes the DMG.
An existing `Rex.app` is left alone: Rex updates itself. Its `rex` command is linked by the app.

## Provisioned hosts

On a host whose provisioning already set up the shell (for example a managed
Linux workstation), run it as the host's user with:

```bash
cd /path/to/dotfiles && ./install.sh --yes --no-packages
```

- **Host environment.** `.bashrc` sources `~/.bash.eba` when it exists, before
  anything else and in every bash (interactive or not), so the host's PATH, mise,
  prompt, completion and helpers still load. Each tool `.bashrc` initialises
  afterwards (mise, direnv, starship, bash-completion, zoxide, fzf, atuin, aws
  and generated completions) is skipped when that file already set it up.
  On Linux `.bashrc` also loads `/etc/bashrc`, as the distribution's own does.
- **Host-managed mise.** When `~/.config/mise/config.toml` is a regular file with
  a `mise.lock` beside it, the provisioning owns the global mise config: the
  installer links neither dotfiles' mise config nor its `conf.d` file and runs
  no `mise install` (no command-line clients, no npm CLIs).
- **Tools already present stay.** Without `--no-packages`, every package and
  pinned tool is skipped when its command is already on PATH (the installer adds
  `~/.local/bin` and mise's shims to PATH first), so a host-installed version is
  never replaced. dnf/apt packages missing from every enabled repository are
  skipped with a note (on EL10: `mysql` comes from `mysql8.4`; fzf, fd, bat,
  ripgrep and git-delta need EPEL).
- **Git.** HTTPS credentials come from `gh` (GitHub) and `glab` (the GitLab
  hosts in `DOTFILES_GITLAB_HOSTS`), one token per host. An existing `~/.git-credentials` keeps working: on Linux the `store`
  helper comes first. Commits and tags are signed only when a GPG secret key
  exists. `core.pager` is `hunk pager`, else `delta`, else Git's default.


## Branches

| Branch | Use it on | Contents |
|--------|-----------|----------|
| `master` | Any machine | The shared base |
| `dotfiles-eba` | EBA workstations (EBA's Ansible installs from it) | `master` plus EBA-specific behaviour, such as the check that its pins match EBA's (`test/eba-versions.sh`) |

Changes flow one way, `master` → `dotfiles-eba`, by merge; never merge
`dotfiles-eba` into `master`. Make a change that helps every machine on
`master`, then sync:

```bash
git switch master && git pull --ff-only
git switch dotfiles-eba && git pull --ff-only
git merge master && git push
```

## Cross-platform support

All dotfiles detect and adapt to the current platform.

| | macOS arm64 | macOS x86_64 | Linux arm64 | Linux x86_64 |
|---|---|---|---|---|
| Packages | Homebrew `/opt/homebrew` | Homebrew `/usr/local` | apt or dnf | apt or dnf |
| Git credentials | gh / glab per host | gh / glab per host | gh / glab per host, then store, libsecret or cache | gh / glab per host, then store, libsecret or cache |
| GPG | Auto-detected | Auto-detected | Auto-detected | Auto-detected |
| `ls` colors | `-G` | `-G` | `--color=auto` | `--color=auto` |
| Ports | `lsof` | `lsof` | `ss` | `ss` |
| File manager | `open .` | `open .` | `xdg-open .` | `xdg-open .` |
| FZF path | `/opt/homebrew/opt/fzf` | `/usr/local/opt/fzf` | `/usr/share/doc/fzf` or `/usr/share/fzf` | `/usr/share/doc/fzf` or `/usr/share/fzf` |

**Linux** (Ubuntu/Debian, Fedora/RHEL/AlmaLinux 9 and 10): `install.sh` installs the base packages apt/dnf offers (skipping ones already on PATH or in no enabled repository; it adds no repository), then installs mise (pinned, checksum-verified) and everything else through it, user-level and without sudo: ruby, node, python, starship, atuin, zoxide, lazygit and lazydocker from `.config/mise/config.toml`; the command-line clients plus smug, tealdeer, procs, sops, eza, Hunk, Claude Code and Codex CLI (the `os = ["linux"]` entries) from `.config/mise/conf.d/dotfiles-clis.toml`. mise checks every download against GitHub's digest or the aqua registry's checksums.

The only direct downloads left are the mise bootstrap (`install/packages.sh`) and the Linux fonts, the Ghostty AppImage and the Rex DMG (`install/desktop.sh`), each pinned with its checksum.

## Machine-specific config

Everything project-specific goes in `~/.bash_local` (not in the repo). The template includes commented examples for:

- Project paths and environment variables
- Database config (Oracle, PostgreSQL)
- Bundler credentials
- Machine-specific exports (`RESTIC_REPOSITORY`, `AWS_PROFILE`)

Machine-specific functions go in `~/.bash_functions` (e.g., Jira time logging, database helpers). See `.bash_functions.template`.

Credentials never go in these files: they go in the vault ([secrets](secrets/README.md)).

### Your own Homebrew packages

Packages only you use go in Homebrew's global Brewfile, not in the dotfiles Brewfile. Homebrew picks its path:
`~/.homebrew/Brewfile` when the `~/.homebrew` folder exists, otherwise `~/.Brewfile` (`$HOMEBREW_BUNDLE_FILE_GLOBAL`
overrides both). Record
each one with Homebrew's own commands; `install.sh` runs `brew bundle --global` after the dotfiles Brewfile, so a
new Mac gets them too.

| Task | Command |
|---|---|
| Add a package (and install it) | `brew bundle add --global NAME && brew bundle --global` |
| Add an app | `brew bundle add --global --cask NAME && brew bundle --global` |
| Stop tracking one | `brew bundle remove --global NAME` (then `brew uninstall NAME` to remove it) |
| See what is installed but listed nowhere | `brew bundle cleanup --global` (lists only; `--force` uninstalls) |

`brew bundle cleanup --global` reads only the global Brewfile, so it also lists the dotfiles Brewfile's packages: read
its list before adding `--force`.

## Repository layout

```text
dotfiles/
├── install.sh                       # Entry point: options, step order, summary
├── install/                         # Installer steps, sourced by install.sh
│   ├── lib.sh                       #   state, platform, helpers
│   ├── links.sh                     #   symlinks, local templates
│   ├── packages.sh                  #   brew/apt/dnf, mise tools, completions
│   ├── brew-skip.py                 #   Brewfile minus what other means installed
│   ├── git.sh                       #   ~/.gitconfig.local
│   └── desktop.sh                   #   fonts, Ghostty (Linux), Rex (macOS), VS Code
├── Brewfile                         # macOS Homebrew packages
├── bin/secret                       # Encrypted credential vault -> ~/.local/bin
├── bin/agent-run                    # Starts AI agents without credentials -> ~/.local/bin
├── README.md
├── CHANGELOG.md
├── .gitignore
│
├── .bash_profile                    # Login shell (brew, PATH, history)
├── .bashrc                          # Interactive shell (options, prompt, tools)
├── .bash_aliases                    # Aliases and functions
├── .bash-preexec.sh                 # Lib required by atuin
│
├── .gitconfig                       # Git (Hunk, GPG, 35+ aliases)
├── .gitignore_global                # Global gitignore
├── .vimrc                           # Vim (vim-plug, 6 plugins)
├── .tmux.conf                       # Tmux (tpm, sessionx, powerkit)
├── .irbrc                           # Ruby IRB
│
├── .bash_local.template             # Template -> ~/.bash_local
├── .bash_functions.template         # Template -> ~/.bash_functions
├── .irbrc.local.template            # Template -> ~/.irbrc.local
├── SECURITY.md                      # Security policy
├── LICENSE                          # MIT License
│
├── .config/
│   ├── starship.toml                # Prompt theme
│   ├── atuin/config.toml            # History sync
│   ├── mise/config.toml             # Tool versions (ruby, node, python, etc.)
│   ├── mise/conf.d/dotfiles-clis.toml  # gh, glab, jira, confluence, aws
│   ├── ghostty/config               # Terminal emulator
│   ├── fd/ignore                    # File finder ignores
│   ├── htop/htoprc                  # Process viewer
│   ├── gh/config.yml                # GitHub CLI
│   ├── glab-cli/aliases.yml         # GitLab CLI
│   └── git/ignore                   # Git ignore (XDG)
```

### Files kept on each machine, not in the repository

| File | Purpose |
|------|---------|
| `~/.secrets.d/` | Encrypted credentials (`secret`), names readable, values not |
| `~/.bash_local` | Machine/project-specific config |
| `~/.bash_functions` | Machine-specific functions (jlog, db helpers) |
| `~/.irbrc.local` | Machine/project-specific IRB helpers |
| `~/.gitconfig.local` | Platform-specific git config (credential helper, GPG) |
| `~/.config/smug/*.yml` | Tmux session layouts |
| `~/.config/glab-cli/config.yml` | GitLab auth tokens |
| `~/.local/share/bash-completion/completions/` | Completion files, loaded on first use: `install.sh` writes `gh` and `glab`; other tools add theirs (one file per command, named after it) |

## Adding a dotfile

1. Add the file to the repo
2. Add its path to `HOME_FILES` or `CONFIG_FILES` in `install/links.sh`
3. Run `./install.sh` -- idempotent (skips existing correct symlinks)

## Updating

Dotfiles are symlinked, so edits in `~` are reflected in the repo. Just commit and push.

```bash
cd ~/dev/dotfiles && git add -p && git commit && git push
```

On another machine: `cd ~/dev/dotfiles && git pull`

## Checks before committing

The full list, including the tests for the secrets tools, is in [AGENTS.md](../AGENTS.md#commands).
