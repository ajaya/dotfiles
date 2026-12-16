# dotfiles Agent Guide

Guidance for AI coding agents working in this dotfiles repository.

## Repository Purpose

This repo manages a cross-platform Bash shell environment for macOS and Linux.
The installer provisions packages, symlinks tracked dotfiles, configures
machine-local Git settings, and creates local template files without
overwriting existing local config.

## Commands

Prefix shell commands with `rtk` when possible.

```bash
rtk bash -n install.sh install/*.sh test/*.sh bin/secret bin/agent-run bin/git-secret-scan .bash_profile .bashrc .bash_aliases .bash_local.template .bash_functions.template
shellcheck -x install.sh test/*.sh bin/secret bin/agent-run bin/git-secret-scan
python3 -m py_compile install/brew-skip.py bin/secretd bin/agent-secret bin/agent-transcript-scrub bin/secretd-approve-ha bin/rotate-secret
rtk test/secret.sh
rtk test/agent-run.sh
rtk test/secretd.sh
rtk test/git-secret-scan.sh
rtk test/rotate-secret.sh
rtk test/brew-skip.sh
rtk test/agent-user-setup.sh
rtk test/bash32.sh
rtk test/cred-backup.sh
rtk test/pdfunlock.sh
rtk test/secretd-approve-ha.sh
rtk test/dry-run.sh
rtk test/idempotence.sh
rtk npx --yes cspell --no-progress --gitignore --dot "**/*"
HOMEBREW_NO_AUTO_UPDATE=1 rtk brew bundle check --file=Brewfile --verbose
```

If `rtk` cannot handle a command form, use the direct command only for that
case.

## Safety Rules

- Read `SECURITY.md` before changing installer, shell startup, Git config, or
  secrets handling.
- Never add real secrets, tokens, personal paths, host names, account names, or
  machine-specific credentials to tracked files.
- Credentials go in the vault (`bin/secret`), never in shell startup or tracked
  files. Keep machine-specific values in local files such as
  `~/.bash_local`, `~/.bash_functions`, `~/.irbrc.local`, or
  `~/.gitconfig.local`.
- Do not use `curl | sh`, `wget | bash`, or dynamic "latest release" install
  logic.
- Prefer `brew`, `apt`, `dnf`, or mise-managed tools. Direct release downloads
  must be pinned and checksum-verified when upstream publishes checksums.
- If a direct-download artifact has no checksum, document the exception in
  `SECURITY.md`.
- `install.sh --dry-run` must not write files or mutate local state.
- `install.sh` never asks a question: `--yes` (implied without a TTY) and
  `--no-packages` must keep working, and a second run must change nothing
  (`sudo` may still ask for a password at a terminal).
- On a provisioned host, `.bashrc` sources `~/.bash.eba` first and every tool
  init skips what it already set up; never initialise mise, starship,
  completion or direnv twice. Leave a host-managed mise config alone
  ([the rule](docs/install.md#provisioned-hosts)).

## Key Files

| File | Purpose |
| ---- | ------- |
| `install.sh` | Installer entry point: options, step order, summary |
| `install/*.sh` | Installer steps: `lib` (helpers), `links`, `packages` (brew/apt/dnf, mise), `git`, `desktop` (fonts, Ghostty, Rex, VS Code), `launchd` (scheduled jobs) |
| `Brewfile` | macOS Homebrew formulae and casks |
| `.config/mise/config.toml` | mise-managed tool versions |
| `vscode/settings.json`, `vscode/extensions.txt` | Personal VS Code keys (merged, never replacing the file) and extensions |
| `vscode/merge-settings.py` | JSONC-preserving merge of the tracked keys |
| `.config/mise/conf.d/dotfiles-clis.toml` | CLIs mise installs on every machine (gh, glab, jira, confluence, aws), plus `os = ["linux"]` entries for what macOS gets from the Brewfile |
| `.bash_profile` | Login shell environment and PATH setup |
| `.bashrc` | Interactive shell startup |
| `.bash_aliases` | Shared aliases and shell functions |
| `.gitconfig` | Shared Git config only; local values belong in `~/.gitconfig.local` |
| `*.template` | Generic local-file templates; no personal or project-specific values |
| `cspell.json` | Repository spelling dictionary |
| `test/dry-run.sh` | Regression check for dry-run behavior |

## Editing Conventions

- Use `apply_patch` for manual edits.
- Keep tracked templates generic and reusable.
- When adding a tool, update all relevant places:
  - `Brewfile` for macOS
  - `.config/mise/conf.d/dotfiles-clis.toml` with `os = ["linux"]` for Linux
    (apt/dnf in `install/packages.sh` only for base packages)
  - `.config/mise/config.toml` if mise should manage it
  - `docs/tools.md` tool tables and usage sections (and `README.md` when it changes what dotfiles supports)
  - `CHANGELOG.md`
  - `SECURITY.md` if installer trust assumptions change
  - `cspell.json` if new tool names are valid vocabulary
- Keep `docs/tools.md` tools grouped by purpose.
- Keep shell scripts portable Bash and verify them with `bash -n`.

## Pre-Commit Checklist

Run the verification commands above before committing. `brew bundle check` may
report newly added formulae or casks until they are installed with:

```bash
HOMEBREW_NO_AUTO_UPDATE=1 rtk brew bundle install --file=Brewfile
```

After verification, check:

```bash
rtk git diff --check
rtk git status --short --branch
```
