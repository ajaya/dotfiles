# Tools and their configuration

What the dotfiles install, grouped by purpose, and how each tool is configured. Installation itself:
[install.md](install.md).

## Installed tools

### Shell Experience

| Tool | What it does | Config |
|------|-------------|--------|
| [Bash](https://www.gnu.org/software/bash/) | Shell | `.bash_profile`, `.bashrc`, `.bash_aliases` |
| [bash-completion](https://github.com/scop/bash-completion) | Tab completion; also loads the files in `~/.local/share/bash-completion/completions` | sourced in `.bashrc` |
| [direnv](https://direnv.net/) | Loads and unloads a folder's `.envrc` as you move around | `.config/direnv/direnv.toml`, hook in `.bashrc` |
| [Starship](https://starship.rs/) | Cross-shell prompt with git, ruby, battery, etc. | `.config/starship.toml` |
| [Atuin](https://atuin.sh/) | Searchable shell history synced across machines | `.config/atuin/config.toml` |
| [FZF](https://github.com/junegunn/fzf) | Fuzzy finder for files, directories, history | keybindings in `.bashrc` |
| [Zoxide](https://github.com/ajeetdsouza/zoxide) | Smarter `cd` -- learns your most-used directories | init in `.bashrc` |
| [Tmux](https://github.com/tmux/tmux) | Terminal multiplexer with tpm, sessionx, powerkit, yank, fzf | `.tmux.conf` |
| [Ghostty](https://ghostty.org/) | GPU-accelerated terminal emulator (Homebrew cask on macOS, AppImage on Linux: [install](install.md#ghostty)) | `.config/ghostty/config` |
| [Rex](https://superlogical.com/) | Terminal workspace with sessions, panes and a `rex` CLI (macOS, Apple silicon) | installed by `install.sh` ([install](install.md#rex)) |

### Git And Code Review

| Tool | What it does | Config |
|------|-------------|--------|
| [Git](https://git-scm.com/) | Version control with Hunk diffs, GPG signing, 35+ aliases | `.gitconfig`, `.gitignore_global` |
| [Hunk](https://github.com/modem-dev/hunk) | Review-first terminal diff viewer | Git pager (`core.pager` in `~/.gitconfig.local`); Brewfile tap on macOS, mise on Linux |
| [lazygit](https://github.com/jesseduffield/lazygit) | Terminal UI for Git workflows | mise |
| [gh](https://cli.github.com/) | GitHub CLI; Git's credential helper for github.com | `.config/gh/config.yml`, `~/.gitconfig.local` |
| [glab](https://gitlab.com/gitlab-org/cli) | GitLab CLI; Git's credential helper for `DOTFILES_GITLAB_HOSTS` | `.config/glab-cli/aliases.yml`, `~/.gitconfig.local` |
| [git-lfs](https://git-lfs.com/) | Large file storage for Git | standalone |
| [git-delta](https://github.com/dandavison/delta) | Diff pager Git falls back to when Hunk is missing | `core.pager` in `~/.gitconfig.local` |
| [gitleaks](https://github.com/gitleaks/gitleaks) | Secret scan before every commit and push, through `git-secret-scan` | hooks in `.gitconfig` ([secrets](secrets/README.md)) |
| [GnuPG](https://gnupg.org/) | GPG signing for git commits | signing config in `.gitconfig` |
| [pinentry-mac](https://github.com/GPGTools/pinentry) | GPG passphrase prompt on macOS | standalone |

### Editing And Text Navigation

| Tool | What it does | Config |
|------|-------------|--------|
| [Vim](https://www.vim.org/) | Text editor with vim-plug and 6 plugins | `.vimrc` |
| [bat](https://github.com/sharkdp/bat) | `cat` with syntax highlighting and line numbers | aliased in `.bash_aliases` |
| [ripgrep](https://github.com/BurntSushi/ripgrep) | Fast recursive `grep` replacement | aliased in `.bash_aliases` |
| [fd](https://github.com/sharkdp/fd) | Fast file finder (`find` replacement) | `.config/fd/ignore` |
| [tealdeer](https://github.com/tealdeer-rs/tealdeer) | Fast `tldr` client -- simplified man pages | aliased as `help` |

### Files And Data

| Tool | What it does | Config |
|------|-------------|--------|
| [eza](https://github.com/eza-community/eza) | Modern `ls` replacement with icons and git status | aliased in `.bash_aliases` |
| [jq](https://jqlang.github.io/jq/) | JSON processor for the command line | standalone |
| [yq](https://github.com/mikefarah/yq) | YAML, XML, TOML, and JSON processor | standalone |
| [MySQL client](https://dev.mysql.com/doc/refman/en/mysql.html) | MySQL command-line client libraries and tools | PATH in `.bash_profile` |
| [PostgreSQL client](https://www.postgresql.org/docs/current/app-psql.html) | `psql` and libpq client tools | PATH in `.bash_profile` |
| [SOPS](https://getsops.io/) | Editor for encrypted files | standalone |
| [age](https://github.com/FiloSottile/age) | File encryption; the vault's cipher (`secret`) | standalone |
| [age-plugin-se](https://github.com/remko/age-plugin-se) | age keys in the Secure Enclave, so Touch ID unlocks the vault (macOS) | standalone |
| [wget](https://www.gnu.org/software/wget/) | File downloader; behind the `download` alias | standalone |

### System And Containers

| Tool | What it does | Config |
|------|-------------|--------|
| [htop](https://htop.dev/) | Interactive process viewer | `.config/htop/htoprc` |
| [procs](https://github.com/dalance/procs) | Modern `ps` replacement with color and tree view | aliased in `.bash_aliases` |
| [dtop](https://dtop.dev/) | Terminal dashboard for Docker container monitoring | standalone |
| [ctop](https://github.com/bcicen/ctop) | Top-like view of container metrics | standalone |
| [asitop](https://github.com/tlkh/asitop) | CPU, GPU and power monitor for Apple silicon (macOS; needs `sudo`) | standalone |
| [dust](https://github.com/bootandy/dust) | Disk usage per folder, largest first | standalone |
| [tree](https://oldmanprogrammer.net/source.php?dir=projects/tree) | Directory listing as a tree | standalone |
| [lazydocker](https://github.com/jesseduffield/lazydocker) | Terminal UI for Docker containers | mise |
| [Smug](https://github.com/ivaaaan/smug) | Tmux session manager | layouts in `~/.config/smug/` |
| [rsync](https://rsync.samba.org/) | File sync (newer than the macOS copy) | standalone |
| [watch](https://gitlab.com/procps-ng/procps) | Re-run a command on an interval | standalone |

### App Development

macOS prerequisites for Rails apps whose services run in Docker. Project
runtimes and tool pins (Ruby, Node, Python, Terraform, ...) come from each
repository's `mise.toml`; SOPS and age are installed by the dotfiles (Brewfile on
macOS, `os = ["linux"]` entries in `.config/mise/conf.d/dotfiles-clis.toml` on Linux).

| Tool | What it does | Config |
|------|-------------|--------|
| [Colima](https://github.com/abiosoft/colima) | Docker engine VM for macOS | `colima start --cpu 4 --memory 8` |
| [Docker Sandboxes (`sbx`)](https://docs.docker.com/sandboxes/) | Lightweight microVM Docker runtime for macOS (Apple silicon) | `sbx-setup --profile <name> --cpus 4 --memory 16g --workspace <dir>` |
| [Docker CLI](https://docs.docker.com/engine/reference/commandline/cli/) + Compose + Buildx | Container CLI, Compose, and Buildx plugins | Docker context `colima` or `sbx-<name>` |
| [AWS CLI](https://aws.amazon.com/cli/) | AWS command line | completion in `.bashrc`; `AWS_PROFILE` in `~/.bash_local` |
| [jira-cli](https://github.com/ankitpokhrel/jira-cli) | Jira from the terminal (`jira`) | token in the vault: `secret run jira -- jira ...` |
| [Oracle Instant Client](https://www.oracle.com/database/technologies/instant-client.html) | `ruby-oci8` libraries and `sqlplus` | `OCI_DIR` in `~/.bash_local` |
| [uv](https://docs.astral.sh/uv/) | Python package and tool runner | standalone |
| [Overmind](https://github.com/DarthSim/overmind) | Runs a Procfile's processes in tmux (`overmind start`) | standalone |

Homebrew's Compose is a Docker CLI plugin. For `docker compose` to find it,
add `$(brew --prefix)/lib/docker/cli-plugins` to `~/.docker/config.json`
(that file also holds registry logins, so it is not tracked here). On Apple
silicon:

```json
"cliPluginsExtraDirs": ["/opt/homebrew/lib/docker/cli-plugins"]
```

### Personal Tools

`go`, `bun`, `iperf3`, `jpeg-xl`, `lima`, `mole`, `nmap`, `ollama`,
and `openapi-generator`: installed from the Brewfile's "Personal tools"
section; none needs dotfiles config. `confluence-cli` is one of the
[command-line clients](install.md#command-line-clients).

### Runtimes And Tool Versions

| Tool | What it does | Config |
|------|-------------|--------|
| [mise](https://mise.jdx.dev/) | Tool version manager for Ruby, Node, Python, and shell tools | `.config/mise/config.toml`, activate in `.bashrc`; Tab completion installed by `install.sh` |

Global npm CLIs are mise tools (`npm:` backend) so they survive Node upgrades:
`bw` (`@bitwarden/cli`), `gws` (`@googleworkspace/cli`), `pinchtab` and
`tmux-ide`. `pi` is its release binary (mise `aqua:` backend). mise installs them with
npm and skips install scripts unless the tool opts in with `npm_args`
(`gws`, `pinchtab`, `tmux-ide`).

### AI And Automation

| Tool | What it does | Config |
|------|-------------|--------|
| [Claude Code](https://www.anthropic.com/claude-code) | Claude coding agent in the terminal | Brewfile cask on macOS; mise `aqua:` on Linux |
| [Codex CLI](https://github.com/openai/codex) | OpenAI coding agent in the terminal | Brewfile cask on macOS; mise `aqua:` on Linux |
| [rtk](https://www.rtk-ai.app/) | CLI proxy for compact command output in AI-assisted workflows | standalone |
| [GitHub Copilot CLI](https://docs.github.com/en/copilot/concepts/agents/about-copilot-cli) | Copilot coding agent in the terminal | standalone |
| [Antigravity CLI](https://antigravity.google/product/antigravity-cli) | Google's coding agent in the terminal (`agy`, macOS) | standalone |


## Configuration

### Bash

Shell loads in this order:

```text
.bash_profile                         # login shell entry point
  -> brew shellenv                    #   Homebrew paths (macOS/Linuxbrew)
  -> ~/.secrets (no vault only)       #   old plain-text credentials; see Credentials
  -> PATH                             #   /usr/local/sbin, keg-only mysql-client and libpq
  -> .bashrc                          #   interactive shell config
       -> brew shellenv               #     non-login shells, if not already set
       -> /etc/bashrc (Linux)         #     distribution defaults
       -> ~/.local/bin on PATH
       -> ~/.bash.eba (when present)  #     provisioned host environment
       -> [non-interactive: mise shims, then stop]
       -> shell options, history      #     cdspell, globstar, nocaseglob, ...
       -> mise                        #     tool version manager (ruby, node, python, etc.)
       -> direnv                      #     per-directory .envrc
       -> starship                    #     prompt
       -> bash-completion             #     tab completion; loads files from
                                      #     ~/.local/share/bash-completion/completions on first use
       -> zoxide                      #     z: jump, zi: interactive picker
       -> fzf                         #     Ctrl-T: find files, Alt-C: cd dir
       -> atuin                       #     Ctrl-R: history search, Up: history
       -> aws completion              #     aws CLI tab completion
       -> ~/.bash_local               #     machine/project config
       -> ~/.bash_functions           #     machine-specific functions
       -> .bash_aliases               #     aliases, functions, compression
```

Each tool is set up once: `.bashrc` skips what `~/.bash.eba` already initialised.

**Shell options** (`.bashrc`):

| Option | Effect |
|--------|--------|
| `histappend` | Append to history file instead of overwriting |
| `cdspell` | Autocorrect minor typos in `cd` arguments |
| `dirspell` | Autocorrect directory names during tab completion |
| `globstar` | `**` matches files and directories recursively |
| `nocaseglob` | Case-insensitive pathname expansion |
| `cmdhist` | Save multi-line commands as one history entry |

**History** (`.bashrc`, after the host environment so these values win):

| Setting | Value |
|---------|-------|
| `HISTCONTROL` | `ignoreboth:erasedups` -- skip duplicates and space-prefixed commands |
| `HISTSIZE` | 100,000 lines in memory |
| `HISTFILESIZE` | 200,000 lines on disk |

### Aliases and Functions

Defined in `.bash_aliases`. All aliases adapt to the current platform.

| Alias | Command | Notes |
|-------|---------|-------|
| `ls` | `eza` (or `ls -G`/`ls --color` fallback) | Translates `-p` to `--classify` for eza |
| `lsm` | `eza -lah --icons --group-directories-first` | Detailed listing with icons |
| `tree` | `eza --tree --icons` | Tree view (eza) |
| `cat` | `bat --paging=never` | Syntax-highlighted cat (bat) |
| `catp` | `bat` | bat with pager |
| `grep` | `rg` | ripgrep (if available) |
| `ps` | `procs` | Modern ps (if available) |
| `up` | `cd ..` | |
| `cls` | `clear; lsm` | Clear screen and list |
| `update` | `brew update && brew upgrade` (macOS), `sudo apt update && sudo apt upgrade -y`, or `sudo dnf upgrade -y` | Uses the first of brew, apt, dnf found |
| `myip` | `curl icanhazip.com` | Public IP address |
| `plz` | Re-run last command with `sudo` | |
| `space` | `df -h` | Disk free space |
| `used` | `du -ch -d 1` | Directory sizes |
| `restart` | `source ~/.bash_profile` | Reload shell config |
| `ports` | `lsof` (mac) / `ss -tlnp` (linux) | Listening ports |
| `reveal` | `open .` (mac) / `xdg-open .` (linux) | Open file manager |
| `download` | `wget -r -p --no-parent ...` | Mirror a web page (needs wget) |
| `help` | `tldr` | Simplified man pages (tealdeer); `help curl` |
| `g` | `z` | zoxide jump, unless a `g` function exists |

| Function | Usage |
|----------|-------|
| `weather` | `weather London` -- terminal weather forecast |
| `incognito` | `incognito start/stop` -- disable/enable history |
| `pman` | `pman grep` -- render man page as PDF |
| `aliases` | `aliases` -- list all aliases and functions with descriptions |

**File compression** (requires jpegoptim, pngquant, oxipng, ghostscript, img2pdf -- installed via Brewfile):

| Function | Usage |
|----------|-------|
| `jpgsize` | `jpgsize photo.jpg 500` -- compress JPEG to target size (KB) |
| `jpgq` | `jpgq photo.jpg 80` -- compress JPEG to quality level (0-100) |
| `pngsmall` | `pngsmall photo.png [60-80]` -- lossy + lossless PNG compression |
| `pdfsmall` | `pdfsmall input.pdf [output.pdf] [screen\|ebook\|printer]` -- compress PDF |
| `pdfunlock` | `pdfunlock file.pdf` -- remove password protection from PDFs |
| `imgs2pdf` | `imgs2pdf output.pdf *.jpg` -- combine images into a single PDF |

### Starship

Cross-shell prompt. Configured in `.config/starship.toml`.

Displays: username, hostname, directory (truncated to 5 levels), git branch/state, ruby version, python version, command duration (>10s), battery (warning at 10%), clock, sudo indicator, error indicator.

Disabled modules: `package`, `nodejs`.

### Atuin

Shell history search and sync. Configured in `.config/atuin/config.toml`, which `install.sh` links on every machine.
Only what differs from Atuin's own defaults, or must not change with them, is set there.

| Setting | Value |
|---------|-------|
| Search mode | Fuzzy |
| Style | Compact |
| Sync | Every 10 minutes; server from `sync_address` in the config; `ATUIN_SYNC_ADDRESS` in `~/.bash_local` overrides it on one machine |
| Secrets filter | On, plus `history_filter` and `cwd_filter`: a command that carries a secret is never saved or synced |
| Enter accept | On (Enter runs selected command; Tab puts it on the prompt to edit) |
| Columns | Exit code, duration, time, command |
| Leading space | The command is saved neither by Atuin nor in `~/.bash_history` (a hook in `.bashrc`) |
| AI conversations | Never recorded (`[threads]` off) |

Keybindings (bound by `atuin init bash`, which `.bashrc` runs; it brings its own bash-preexec):

| Key | Action |
|-----|--------|
| `Ctrl-R` | Search history (replaces default); again: this repository, directory, terminal, machine |
| `Up arrow` | Browse this terminal's own commands, newest first |

### FZF

Fuzzy finder. `.bashrc` runs `fzf --bash` for the key bindings and completion; only when that is unavailable
(fzf older than 0.48) does it source the files the Homebrew or distribution package ships.

| Key | Action |
|-----|--------|
| `Ctrl-T` | Find and insert a file path |
| `Alt-C` | Find and cd into a directory |

### Zoxide

Smarter `cd` that learns your most-used directories. Initialized in `.bashrc`.

| Command | Action |
|---------|--------|
| `z foo` | Jump to the most-used directory matching "foo" |
| `zi foo` | Interactive picker with FZF |

### Git

Configured in `.gitconfig`; the pager is chosen per machine (Hunk, else delta).

**Hunk** (diff pager):

| Command | Action |
|---------|--------|
| `git diff` | Review working tree changes in Hunk |
| `git show` | Review commit changes in Hunk |
| `hunk diff` | Review current repo changes, including untracked files |

**Diff and merge:**

| Tool | Usage |
|------|-------|
| VS Code | `diff.tool` and `merge.tool` are Git's built-in `vscode` tool: `git difftool` / `git mergetool` open VS Code |
| zdiff3 | Conflicts show base + ours + theirs |
| rerere | Remembers conflict resolutions for reuse |

**Signing:** commits and tags are GPG-signed when a GPG secret key exists (see below).

**Key settings:**

| Setting | Value |
|---------|-------|
| `push.autoSetupRemote` | Auto-create remote tracking branch on first push |
| `pull.ff` | `only` -- refuse non-fast-forward pulls |
| `fetch.prune` | Auto-remove stale remote branches |
| `rebase.autoSquash` | Auto-squash `fixup!` commits |
| `rebase.autoStash` | Stash before rebase, apply after |
| `branch.sort` | Most recent branches first |
| `transfer.fsckObjects` | Verify object integrity |

**Credentials:** Set per-platform by `install.sh` into `~/.gitconfig.local`.
Each host's own CLI supplies its token: `gh auth git-credential` for
`github.com` and `gist.github.com`, and `glab auth git-credential` for each GitLab host listed
in `DOTFILES_GITLAB_HOSTS` (space-separated; none by default), both
through mise's shims so upgrades and GUI apps keep working. Log in once with
`gh auth login` / `glab auth login --hostname <host>`. The generic helper is
empty on macOS (no osxkeychain, no Git Credential Manager); on Linux an
existing `~/.git-credentials` keeps working (`store` first), then
libsecret or cache.

**Signing and pager:** `install.sh` sets `commit.gpgsign`/`tag.gpgsign` to
`true` only when GPG has a secret key (rerun it after adding one), and
`core.pager` to `hunk pager`, else `delta`, else Git's default. Set `DOTFILES_GITHUB_USERNAME` before
install to write a GitHub-specific username into local config.

**Aliases** (35+):

```text
# Shortcuts
git a               Interactive staging (add -p)
git b               Branch
git co              Checkout
git cp              Cherry-pick
git d               Diff
git s               Status (short)
git p               Push

# Commits
git ci              Commit (signed when a GPG key exists)
git cns             Commit without signing
git amend           Amend last commit, keep message
git wip             Stage all + commit "WIP"
git unwip           Undo WIP commit
git fixup SHA       Create fixup commit for SHA

# History
git l               One-line graph log
git lg              Graph log (no merges)
git hist            Detailed graph with dates and authors
git last            Last commit with file stats
git today           Your commits today
git standup         Your commits since yesterday
git contributors    Contributor stats

# Diff
git staged          Staged changes
git unstaged        Unstaged changes

# Branches
git branches        All branches (local + remote)
git remotes         List remotes
git fresh           Fetch all + prune + status
git cleanup         Delete merged branches (keeps main/master/develop)

# Rebase
git up              Pull with rebase + autostash
git pwl             Push --force-with-lease
git r               Interactive rebase

# Worktrees
git wta             Add worktree
git wtl             List worktrees
git wtr             Remove worktree
git wtp             Prune worktrees

# Utilities
git root            Print repo root path
git whoami          Configured name and email
git aliases         List all aliases
git ignore LANG     Generate .gitignore from gitignore.io
git undo            Undo last commit (keep changes)
git nuke            Reset to the upstream branch (dangerous!)
```

Full list: `git aliases`

### GitHub CLI (gh)

Configured in `.config/gh/config.yml`. Uses HTTPS protocol. `co` alias runs `pr checkout`.

Auth managed by `gh auth login` (stored in system keychain).

### GitLab CLI (glab)

Aliases in `.config/glab-cli/aliases.yml`:

| Alias | Command |
|-------|---------|
| `glab ci` | View pipeline status |
| `glab co` | Checkout a merge request |

Auth managed by `glab auth login` (stored in `~/.config/glab-cli/config.yml`, not in dotfiles).

### lazygit

Terminal UI for common Git workflows.

| Command | Action |
|---------|--------|
| `lazygit` | Open the Git TUI for the current repository |

### Vim

Configured in `.vimrc` for casual editing -- search, replace, log viewing. Uses [vim-plug](https://github.com/junegunn/vim-plug) for plugin management (auto-installed on first run).

**Settings:**

| Setting | Value |
|---------|-------|
| Line numbers | On |
| Cursor line | Highlighted |
| Mouse | All modes (`mouse=a`) |
| Clipboard | System clipboard (yank/paste shared with OS) |
| Tab width | 2 spaces (expandtab) |
| Search | Incremental, highlighted, case-smart |
| `gdefault` | `:s` replaces all occurrences by default |
| Scroll offset | 5 lines above/below cursor |

**Search and replace:**

| Key / Command | Action |
|---------------|--------|
| `/pattern` | Search forward |
| `?pattern` | Search backward |
| `n` / `N` | Next / previous match |
| `*` | Search word under cursor |
| Visual select + `*` | Search for selected text |
| `Esc` | Clear search highlights |
| `:%s/old/new/` | Replace all in file (no `/g` needed) |
| `:%s/old/new/c` | Replace all with confirmation |
| `:5,20s/old/new/` | Replace in lines 5--20 |

**Copy/paste:** `clipboard=unnamed` connects vim to the system clipboard. With `mouse=a`, use Option+drag in Ghostty for terminal text selection, or drag + `y` for vim yank to clipboard.

**Plugins** (6, managed by vim-plug):

| Plugin | Purpose | Key commands |
|--------|---------|-------------|
| [AnsiEsc](https://github.com/powerman/vim-plugin-AnsiEsc) | Render ANSI colors (auto on `*.log`) | `:AnsiEsc` toggle |
| [vim-surround](https://github.com/tpope/vim-surround) | Change/add/delete surroundings | `cs"'` `ds"` `ysiw"` `S"` |
| [vim-repeat](https://github.com/tpope/vim-repeat) | Dot-repeat for surround and others | `.` repeats plugin commands |
| [vim-commentary](https://github.com/tpope/vim-commentary) | Toggle comments | `gcc` line, `gc` selection, `gcap` paragraph |
| [vim-visual-star-search](https://github.com/nelstrom/vim-visual-star-search) | Search for visual selection | Select text, press `*` |
| [emmet-vim](https://github.com/mattn/emmet-vim) | HTML/CSS shorthand expansion | `Ctrl-y ,` expand |

**Filetype detection:** `.bash*` and `.env*` -> shell. `*.properties` -> Java properties.

Update plugins: `:PlugUpdate`

### Tmux

Configured in `.tmux.conf`. Uses [TPM](https://github.com/tmux-plugins/tpm) for plugins.

| Plugin | Purpose |
|--------|---------|
| tpm | The plugin manager |
| tmux-sensible | Sensible defaults |
| tmux-pain-control | Intuitive pane navigation and resizing |
| tmux-mode-indicator | Shows current mode in status bar |
| tmux-power-zoom | Toggle pane zoom |
| tmux-yank | Copy to system clipboard |
| tmux-fzf | FZF integration for sessions, windows, panes |
| tmux-sessionx | Session manager (`prefix + O`) |
| tmux-palette | Command palette (`Ctrl-Space`, no prefix); `Alt-f` finds a pane, `Alt-m` moves one |
| tmux-powerkit | Status bar: datetime, battery, CPU, memory, git, hostname |

Mouse enabled. Catppuccin Mocha theme. Status bar shows date, time, and mode.

First-time setup:

```bash
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
# Inside tmux: prefix + I to install plugins
```

### Ghostty

Terminal emulator ([install](install.md#ghostty)). Configured in `.config/ghostty/config`.

| Setting | Value |
|---------|-------|
| Theme | Tokyo Night |
| Font | IosevkaTerm Nerd Font, 11pt |
| Background | 98% opacity with blur |
| Cursor | Bar, no blink |
| Copy on select | On (auto-copies to clipboard) |
| Window state | Restored on restart |
| Shell integration | Detected automatically; `ssh-env` and `ssh-terminfo` features on |

### htop

Process viewer. Configured in `.config/htop/htoprc`.

| Setting | Value |
|---------|-------|
| Color scheme | Black Night |
| Sort | CPU% descending |
| Kernel/userland threads | Hidden |
| CPU detail | Broken into usr/sys/nice/irq |
| CPU frequency | Shown |
| Layout | Two columns: CPU/battery (left), memory/disk/network (right) |
| Screens | Main (processes), I/O (disk rates) |

### bat

`cat` replacement with syntax highlighting and line numbers. Aliased as `cat` in `.bash_aliases`.

| Command | Action |
|---------|--------|
| `cat file.rb` | Syntax-highlighted output (no pager) |
| `catp file.rb` | Same but with pager for long files |
| `bat --list-themes` | Preview available color themes |

### ripgrep (rg)

Fast recursive grep. Aliased as `grep` in `.bash_aliases`.

| Command | Action |
|---------|--------|
| `grep pattern` | Recursive search in current directory |
| `rg -i pattern` | Case-insensitive search |
| `rg pattern -t ruby` | Search only Ruby files |
| `rg pattern -g '*.yml'` | Search only YAML files |
| `rg -l pattern` | List matching files only |

### eza

Modern `ls` replacement with icons and git status. Aliased as `ls` in `.bash_aliases`.

| Command | Action |
|---------|--------|
| `ls` | List files (eza). `-p` auto-translates to `--classify` |
| `ls -apl` | Works as expected -- `-p` is stripped and `--classify` added |
| `lsm` | Detailed list with icons, grouped directories first |
| `tree` | Tree view with icons |

### jq

JSON processor. Use it to parse and transform JSON from APIs and files.

| Command | Action |
|---------|--------|
| `curl ... \| jq .` | Pretty-print JSON |
| `jq '.key'` | Extract a key |
| `jq '.items[] \| .name'` | Extract nested values |

### yq

YAML, XML, TOML, and JSON processor. Use it for config files and structured CLI output.

| Command | Action |
|---------|--------|
| `yq '.key' file.yml` | Read a YAML key |
| `yq -o=json file.yml` | Convert YAML to JSON |
| `yq -i '.key = "value"' file.yml` | Edit a YAML file in place |

### tealdeer (tldr)

Simplified man pages with practical examples. Aliased as `help` in `.bash_aliases`.

| Command | Action |
|---------|--------|
| `help curl` | Show common curl examples |
| `tldr --update` | Update the local page cache |

### procs

Modern `ps` replacement. Aliased as `ps` in `.bash_aliases`.

| Command | Action |
|---------|--------|
| `ps` | List all processes (color, sortable) |
| `procs ruby` | Filter processes matching "ruby" |
| `procs --tree` | Process tree view |

### fd

Fast file finder. Ignore patterns in `.config/fd/ignore`:

- `.git`
- `Library/CloudStorage`, `Library/Mobile Documents`, `Library/Application Support/CloudDocs`

### dtop

Docker terminal dashboard installed by Homebrew.

| Command | Action |
|---------|--------|
| `dtop` | Monitor local Docker containers |

### lazydocker

Terminal UI for Docker containers and compose services.

| Command | Action |
|---------|--------|
| `lazydocker` | Open the Docker TUI |

### MySQL Client

macOS installs `mysql-client` with Homebrew as a keg-only formula. `.bash_profile`
adds the client bin directory to `PATH`. Linux installs the distro package:
`default-mysql-client` on apt systems and `mysql` on dnf systems.

| Command | Action |
|---------|--------|
| `mysql --version` | Verify the MySQL client is available |
| `mysql -h HOST -u USER -p` | Connect to a MySQL server |

### PostgreSQL Client

macOS installs `libpq` with Homebrew as a keg-only formula. `.bash_profile`
adds the client bin directory to `PATH`. Linux installs `postgresql-client` on
apt systems and `postgresql` on dnf systems.

| Command | Action |
|---------|--------|
| `psql --version` | Verify the PostgreSQL client is available |
| `psql "postgresql://USER@HOST/DB"` | Connect to a PostgreSQL server |

### SOPS

Editor for encrypted YAML, JSON, ENV, INI, and binary files.

| Command | Action |
|---------|--------|
| `sops --version` | Verify SOPS is available |
| `sops secrets.yml` | Edit an encrypted file |
| `sops -d secrets.yml` | Decrypt to stdout |

### rtk

CLI proxy for compact command output in AI-assisted workflows.

| Command | Action |
|---------|--------|
| `rtk <command>` | Run a command with compact, structured output |

### Claude Code

Claude coding agent for the terminal, installed as the `claude` command.

| Command | Action |
|---------|--------|
| `claude` | Start Claude Code |

### Codex CLI

OpenAI coding agent for the terminal, installed as the `codex` command.

| Command | Action |
|---------|--------|
| `codex` | Start Codex CLI |

### GitHub Copilot CLI

Copilot coding agent for the terminal, installed as the `copilot` command.

| Command | Action |
|---------|--------|
| `copilot` | Start or use GitHub Copilot CLI |

### Antigravity CLI

Google's coding agent for the terminal, installed as the `agy` command (Brewfile cask `antigravity-cli`).

| Command | Action |
|---|---|
| `agy` | Start Antigravity CLI |

Every agent above (`claude`, `codex`, `agy`, `copilot`, `pi`, ...) is an alias for `agent-run <agent>`, which starts
it without credential-like variables ([secrets](secrets/README.md#ai-agents-in-your-session)).

### Ruby (IRB)

Configured in `.irbrc`: 10,000 history entries and custom completion dialog colors. Machine/project helpers live in `~/.irbrc.local`, created from `.irbrc.local.template`.

### Global Gitignore

Two files:

| File | Applied via |
|------|-------------|
| `.gitignore_global` | `core.excludesfile` in `.gitconfig` |
| `.config/git/ignore` | Git XDG convention (automatic) |

`.gitignore_global` ignores macOS metadata (`.DS_Store`, `._*`, `.Spotlight-V100`, ...), editor files (`*.swp`, `*.swo`,
`*~`, `*.bak`, `.idea/`, `.vscode/settings.json`, `*.sublime-workspace`), `.env.local`, `.env.*.local`, `*.log` and
`.claude/settings.local.json`. It does not ignore a plain `.env`. `.config/git/ignore` ignores only
`.claude/settings.local.json`.
