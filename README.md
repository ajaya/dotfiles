# dotfiles

Bash shell environment for macOS and Linux (arm64 and x86_64). One repository, one install script, every machine
configured the same way, and credentials kept out of reach of AI coding agents.

Security policy: [SECURITY.md](SECURITY.md). Guidance for agents working in this repository: [AGENTS.md](AGENTS.md).

## What it sets up

| Area | What you get | Details |
|---|---|---|
| Install | One idempotent script for macOS, Linux and provisioned hosts; `--dry-run`, asks no questions | [docs/install.md](docs/install.md) |
| Shell and tools | Bash with Starship, Atuin, FZF, zoxide, tmux, Ghostty; modern `ls`/`cat`/`grep`/`ps`; Vim | [docs/tools.md](docs/tools.md) |
| Git | Hunk pager, signing when a GPG key exists, 35+ aliases, one token per host from `gh`/`glab` | [docs/tools.md#git](docs/tools.md#git) |
| Runtimes | mise for Ruby, Node, Python and pinned CLIs (gh, glab, jira, confluence, aws) | [docs/install.md#command-line-clients](docs/install.md#command-line-clients) |
| Machine settings | `~/.bash_local`, `~/.bash_functions`, `~/.gitconfig.local`, never in the repository | [docs/install.md#machine-specific-config](docs/install.md#machine-specific-config) |
| Credentials | An encrypted vault (`secret`), Touch ID on macOS; nothing secret in the shell environment | [docs/secrets/](docs/secrets/README.md) |
| AI agents | Agents start without credentials; a separate `agent` user and a broker for unattended runs | [docs/secrets/](docs/secrets/README.md#ai-agents-in-your-session) |
| Rotation | `rotate-secret`: status, guided rotation of each credential and its copies, reminders | [docs/secrets/](docs/secrets/README.md#rotating-a-credential) |

## Set up a new machine

```bash
git clone https://github.com/<your-username>/dotfiles.git ~/dev/dotfiles
cd ~/dev/dotfiles
./install.sh --dry-run            # see what would change
./install.sh                      # packages, links, Git config, local templates
```

Then, once per machine:

1. **Your settings:** `vim ~/.bash_local` (project paths, `SECRET_UNLOCK`, `DOTFILES_GITLAB_HOSTS`, ...), then
   open a new shell or run `source ~/.bash_local`: the installer reads these variables from its own environment.
2. **Git identity:** `export DOTFILES_GIT_NAME="Your Name" DOTFILES_GIT_EMAIL="you@example.com"`, then `./install.sh`
   again to write `~/.gitconfig.local` (and the GitLab credential helpers for `DOTFILES_GITLAB_HOSTS`).
3. **Git hosts:** `gh auth login`; `glab auth login --hostname <host>` for each GitLab host.
4. **Credential vault:** `secret init --recovery age1...` (keep the recovery key's private half offline), then
   `secret set GROUP NAME` for each credential. Moving from an old `~/.secrets` file: `secret import GROUP ~/.secrets`.
5. **Restart the shell** (`restart`) so the new configuration and agent aliases load.

A host whose provisioning already set up the shell: `./install.sh --yes --no-packages`
([provisioned hosts](docs/install.md#provisioned-hosts)).

## Everyday use

| Task | Command |
|---|---|
| Use a credential | `secret run GROUP -- command` (Touch ID), or `secret unlock` once in the morning |
| See what is in the vault | `secret ls` (names only) |
| Start an AI agent | `claude`, `codex`, ... (aliases start them through `agent-run`, without credentials) |
| Check credentials | `rotate-secret status`; `rotate-secret ID` to rotate one |
| Back up a credential file before changing it | `cred-backup add PATH` |
| Install a package only you use | `brew bundle add --global NAME && brew bundle --global` ([your own packages](docs/install.md#your-own-homebrew-packages)) |
| Reload the shell | `restart` |
| List aliases and functions | `aliases`, `git aliases` |

## Run AI agents unattended

Opt-in: `install.sh` never sets this up.

1. Once: `AGENT_PRIVATE_DIRS` in `~/.bash_local` (your projects folders), `sudo bin/agent-user-setup --apply`,
   `sudo bin/agent-egress install`, the agent's own scoped tokens in `*-agent` vault groups, and its Claude login.
2. Each night: `secretd open --for 10h --raw github-agent`, then start the agent as the `agent` user.
3. Each morning: `secretd log`, `secretd close`, review its pull requests.

Step by step: [your first unattended night](docs/secrets/README.md#your-first-unattended-night).

## Keep machines in step

| Task | How |
|---|---|
| Update a machine | `cd ~/dev/dotfiles && git pull`, then `./install.sh` (a second run changes nothing) |
| Change a dotfile | Edit it in `~` (it is a symlink), then commit and push from the repository |
| Add a dotfile | [docs/install.md#adding-a-dotfile](docs/install.md#adding-a-dotfile) |
| Branches | `master` for every machine; a work branch gets `master` merged in ([branches](docs/install.md#branches)) |
| Before committing | The checks in [AGENTS.md](AGENTS.md#commands) |

## Documents

| Document | Contents |
|---|---|
| [docs/install.md](docs/install.md) | Installer options, platforms, provisioned hosts, fonts, VS Code, Ghostty, repository layout |
| [docs/tools.md](docs/tools.md) | Every tool, its aliases and its configuration |
| [docs/secrets/README.md](docs/secrets/README.md) | Credentials and AI agents: how it works (with diagrams), setup, commands |
| [docs/secrets/strategy.md](docs/secrets/strategy.md) | Why it is built this way: threat model, tiers, unattended design, alternatives |
| [docs/secrets/rotate-secret.md](docs/secrets/rotate-secret.md) | How `rotate-secret` works |
| [docs/secrets/research.md](docs/secrets/research.md) | What else existed in December 2026, compared with this design |
| [SECURITY.md](SECURITY.md) | Installer trust model, secrets policy, reporting |
| [CHANGELOG.md](CHANGELOG.md) | Changes by release |
