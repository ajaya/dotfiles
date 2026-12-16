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
| `--yes`, `-y` | Ask no questions. Implied when stdin/stdout is not a terminal (`ssh host cmd`, Ansible, CI); `sudo` then runs as `sudo -n` and fails instead of asking for a password. In a terminal without `--yes`, `sudo` may still ask for your password |
| `--no-packages` | No `sudo` and no system packages: skip brew, apt/dnf, Ghostty, Rex and the full `mise install`. Still does the user-level steps: links dotfiles, the [launchd jobs](#scheduled-jobs-macos), Git config, templates, completions, the [command-line clients](#command-line-clients) through mise (unless the host manages the global mise config), the Linux [fonts](#fonts) and the [VS Code](#vs-code) settings and extensions |

The install script runs these steps, in this order:

1. **System packages** (not with `--no-packages`). macOS: `brew bundle` on the `Brewfile`, skipping entries already
   installed by other means (a formula whose command is on PATH outside `/bin` and `/usr/bin`, a cask whose app or
   command exists; `install/brew-skip.py` names each one, and `brew bundle` skips them through
   `HOMEBREW_BUNDLE_BREW_SKIP` and `HOMEBREW_BUNDLE_CASK_SKIP`), then `brew bundle --global` for
   [your own packages](#your-own-homebrew-packages). Linux: the base packages in `install/packages.sh` through
   apt or dnf (no repository is added). Debian and Ubuntu name two tools `fdfind` and `batcat`; when `fd` or `bat`
   is missing, the installer links the Debian name as `~/.local/bin/fd` or `~/.local/bin/bat`.
2. **Links**: the files in `HOME_FILES` and `CONFIG_FILES` become symlinks into the repository, and the commands in
   `BIN_FILES` are linked into `~/.local/bin` (all three lists are in `install/links.sh`). An existing regular
   file is first copied to `~/.dotfiles-backup-<timestamp>/`, keeping its path.
3. **Scheduled jobs** (macOS): two launchd jobs ([below](#scheduled-jobs-macos)).
4. **mise tools**: the full `mise install` (not with `--no-packages`), then the [command-line clients](#command-line-clients).
5. **Git**: credential helpers, GPG program, signing and pager, written to `~/.gitconfig.local`
   ([settings](#git-settings-the-installer-reads)).
6. **Desktop**: Linux [fonts](#fonts) and [Ghostty](#ghostty); macOS [Rex](#rex); then the [VS Code](#vs-code) settings and
   extensions when `code` is on PATH.
7. **Completions**: `gh`, `glab` and `mise` completion files in `~/.local/share/bash-completion/completions`.
8. **Templates**: `~/.bash_local`, `~/.bash_functions` and `~/.irbrc.local` are created from the `*.template`
   files, never overwritten.

The script is idempotent: a second run links nothing, backs up nothing, leaves
`~/.gitconfig.local` and generated completions untouched, and exits 0. It exits
non-zero when a step fails (an optional tool install failing is reported in the
summary after everything else has run).

## Scheduled jobs (macOS)

`install/launchd.sh` writes two LaunchAgents to `~/Library/LaunchAgents` and loads them (also with `--no-packages`).
Each runs daily and logs to `~/Library/Logs/<name>.log`:

| Label | Time | Runs |
|---|---|---|
| `io.dotfiles.agent-transcript-scrub` | 03:30 | `agent-transcript-scrub`: redacts secrets in AI agent transcripts |
| `io.dotfiles.rotate-secret-remind` | 09:00 | `rotate-secret remind`: phone notification when a credential is due (reads records only, decrypts nothing) |

The jobs load only when `HOME` is the account's real home folder; with any other `HOME` (the tests') the plist is
written and not loaded. Remove one with `launchctl bootout gui/$(id -u)/LABEL` and delete its plist.

## Git settings the installer reads

Set these in the environment before `./install.sh` (a variable in `~/.bash_local` counts once the shell has loaded it):

| Variable | Effect |
|---|---|
| `DOTFILES_GIT_NAME`, `DOTFILES_GIT_EMAIL` | `user.name` and `user.email` in `~/.gitconfig.local` |
| `DOTFILES_GIT_SIGNINGKEY` | `user.signingkey`, and turns commit and tag signing on when `gpg` is installed, even if it lists no secret key |
| `DOTFILES_GITHUB_USERNAME` | A GitHub-specific username for `github.com` |
| `DOTFILES_GITLAB_HOSTS` | Space-separated GitLab hosts that get `glab` as their credential helper |

## Command-line clients

gh, glab, jira, confluence and aws come from `.config/mise/conf.d/dotfiles-clis.toml`, linked to
`~/.config/mise/conf.d/`, with exact versions pinned there on every platform. The installer runs `mise install` for
exactly these tools, user-level and without `sudo`, also with `--no-packages`; mise's shims and activated paths put
them ahead of any Homebrew or distro copy. The same file's `os = ["linux"]` entries are the Linux tools macOS gets
from the Brewfile. A host that manages its own mise config gets none of this: see
[provisioned hosts](#provisioned-hosts).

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
  `settingsSync.ignoredSettings` (the host's Ansible merges them on its machines).
- **Not tracked on purpose:** machine paths, Ruby formatter settings (Ruby LSP
  formats Ruby), personal connections, Copilot/chat/MCP keys, `yaml.schemas`,
  and `claudeCode.allowDangerouslySkipPermissions` (add it yourself).
- Extensions that the host's repositories already recommend are not listed.

## Fonts

macOS: the Brewfile casks (Iosevka, Iosevka Term, JetBrains Mono Nerd Fonts).
Linux (also with `--no-packages`, no `sudo`): Iosevka Nerd Font (VS Code) and
IosevkaTerm Nerd Font (Ghostty) in `~/.local/share/fonts/<name>NerdFont/` with
their four base styles (Regular, Bold, Italic, Bold Italic; the archives' other
weights would take ~1 GB), then `fc-cache`. The release and the SHA-256 digests
are pinned in `install/desktop.sh`; each archive is checked against its digest,
downloaded into `~/.cache/dotfiles` and removed after unpacking, and a `.sha256`
marker makes reruns download nothing.

## Ghostty

macOS: the Brewfile cask. Linux (package path only, not `--no-packages`):
Ghostty has no official Linux package, Flathub app or EPEL package, so the
installer puts the AppImage built by
[pkgforge-dev/ghostty-appimage](https://github.com/pkgforge-dev/ghostty-appimage)
in `~/.local/opt/ghostty`, links `~/.local/bin/ghostty` and adds a desktop entry.
The version and the SHA-256 digests are pinned in `install/desktop.sh` (the
build's CI verifies upstream's minisign on the source). It is skipped when a
`ghostty` package is installed. `.config/ghostty/config` turns on `ssh-terminfo`
and `ssh-env`, so Ghostty installs its terminfo on hosts it SSHes to.

## Rex

macOS on Apple silicon (package path only, not `--no-packages`): Rex has no Homebrew cask, so the installer
downloads the DMG pinned in `install/desktop.sh` (version and SHA-256) into `~/.cache/dotfiles`, checks the
SHA-256, a `codesign` requirement naming the vendor's Developer ID team, and Gatekeeper's notarization check
(`spctl --assess`), copies `Rex.app` into `/Applications` (or `~/Applications` when that is not writable) and
deletes the DMG. An existing `Rex.app` is left alone: Rex updates itself. Its `rex` command is linked by the app.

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
  no `mise install` (no command-line clients, no npm CLIs). A locked
  `mise install` on such a host reads every `conf.d/*.toml` and would refuse tools
  its lock does not pin, so the host's own lock provides the clients; there
  `--no-packages` is links and local config only. This is the one full statement
  of the rule; other documents link here.
- **Tools already present stay.** Without `--no-packages`, every package and
  pinned tool is skipped when its command is already on PATH (the installer adds
  `~/.local/bin` and mise's shims to PATH first), so a host-installed version is
  never replaced. dnf/apt packages missing from every enabled repository are
  skipped with a note (on EL10: `mysql` comes from `mysql8.4`; fzf, fd, bat,
  ripgrep and git-delta need EPEL).
- **Git.** HTTPS credentials come from `gh` (GitHub) and `glab` (the GitLab
  hosts in `DOTFILES_GITLAB_HOSTS`), one token per host. An existing `~/.git-credentials` keeps working: on Linux the `store`
  helper comes first. Commits and tags are signed only when a GPG secret key
  exists (or `DOTFILES_GIT_SIGNINGKEY` is set). `core.pager` is `hunk pager`, else `delta`, else Git's default.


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

**Linux** (Ubuntu/Debian, Fedora/RHEL/AlmaLinux 9 and 10): `install.sh` installs the base packages apt/dnf offers
(`APT_PACKAGES` and `DNF_PACKAGES` in `install/packages.sh`; it skips ones already on PATH or in no enabled
repository and adds no repository), then installs mise (the version pinned in `install/packages.sh`, checksum-verified)
and everything else through it, user-level and without sudo: the tools in `.config/mise/config.toml`, the command-line
clients, and the `os = ["linux"]` entries in `.config/mise/conf.d/dotfiles-clis.toml`. mise checks every download
against GitHub's digest or the aqua registry's checksums.

The only direct downloads left are the mise bootstrap (`install/packages.sh`) and the Linux fonts, the Ghostty AppImage
and the Rex DMG (`install/desktop.sh`), each pinned with its checksum.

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

| Path | Contents |
|---|---|
| `install.sh`, `install/` | Entry point and its steps (`lib`, `links`, `packages`, `git`, `desktop`, `launchd`, `brew-skip.py`) |
| `bin/` | Commands linked into `~/.local/bin` (`BIN_FILES` in `install/links.sh`), plus `agent-user-setup` and `agent-egress`, which run from the checkout |
| `agent/` | Settings templates and the network allowlist for the unattended `agent` user |
| `.bash_profile`, `.bashrc`, `.bash_aliases` | Login shell, interactive shell, aliases and functions |
| `.gitconfig`, `.gitignore_global`, `.vimrc`, `.tmux.conf`, `.irbrc` | Linked into `~` |
| `.config/` | Tool configuration linked into `~/.config` (`CONFIG_FILES` in `install/links.sh`) |
| `*.template` | Sources of the local files `~/.bash_local`, `~/.bash_functions`, `~/.irbrc.local` |
| `Brewfile` | macOS Homebrew formulae and casks |
| `vscode/` | VS Code settings, extensions and the merge script |
| `docs/` | This documentation; `docs/secrets/` covers credentials and agents |
| `test/` | Test scripts ([AGENTS.md](../AGENTS.md#commands) lists them) |
| `.envrc`, `.shellcheckrc`, `cspell.json` | Working on this repository: PATH and tool check, shellcheck options, spelling words |
| `README.md`, `AGENTS.md`, `SECURITY.md`, `CHANGELOG.md`, `LICENSE` | Overview, agent guide, security policy, changes, MIT license |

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
