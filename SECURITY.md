# Security Policy

This repository manages local shell/tooling configuration and an installer that modifies user environment state.

## Scope

Security review focus areas:

- `install.sh` and `install/*.sh`: package install and download/execute behavior
- handling of secrets and credentials (`~/.secrets`, `~/.bash_local`, git credentials)
- machine-local vs tracked configuration boundaries

## Installer Trust Model

`install.sh` should follow these rules:

- Never execute remote scripts via `curl | sh` or equivalent.
- Prefer OS package managers (`brew`, `apt`, `dnf`).
- Language package manager installs must use explicit package names and run after the toolchain is provisioned by mise.
- If downloading release artifacts directly, use pinned versions and verify checksums/signatures whenever available.
- If upstream does not publish checksums for a release artifact, keep the version pinned, use HTTPS, and document the exception in this file.
- `--dry-run` must not write files or mutate local state.
- Platform-specific mutable settings belong in machine-local files (`~/.gitconfig.local`), not tracked dotfiles.
- Never ask a question: non-interactive runs (`--yes`, or no TTY) use `sudo -n`, which fails instead of asking. In a terminal `sudo` may still ask for your password. `--no-packages` uses no `sudo` and installs no system packages (only the user-level command-line clients through mise).
- Do not replace a tool the host already provides (command on PATH), and leave a host-managed mise config alone ([rule](docs/install.md#provisioned-hosts)).
- Add no apt or dnf repositories. The Brewfile taps four Homebrew repositories: `docker/tap` (Docker Sandboxes `sbx`), `modem-dev/tap` (Hunk) and `oven-sh/bun` (Bun) are the vendors' own taps; `instantclienttap/instantclient` (Oracle Instant Client) is a community tap, not Oracle's. `install/packages.sh` trusts only the taps explicitly declared in `Brewfile`. A new tap needs the same justification here.
- Release binaries come through mise, not hand-written downloads: `.config/mise/conf.d/dotfiles-clis.toml` pins exact versions, and mise verifies each artifact against the aqua registry's checksums or GitHub's published asset digest (plus attestations where published). Its `os = ["linux"]` entries are what macOS gets from the Brewfile.
- Direct downloads in the installer are limited to the mise bootstrap (checked against its `SHASUMS256.txt`), the Linux Nerd Fonts and the Ghostty AppImage (checked against pinned GitHub digests), and the Rex DMG on macOS (below).

Current checksum exceptions:

- Rex (macOS, Apple silicon) has no Homebrew cask and its vendor publishes no checksum, only a Sparkle
  EdDSA signature in its update feed. `install/desktop.sh` pins the version and the SHA-256 recorded from the
  download over HTTPS, and copies the app only when `codesign --verify --deep --strict` passes with a code
  requirement naming Developer ID team `AG92C3PT77` (Superlogical, Inc.) and Gatekeeper (`spctl --assess`)
  accepts it as notarized. An existing `Rex.app` is never
  replaced: it updates itself.

Third-party build (pinned, checksum-verified):

- Ghostty AppImage for Linux from `pkgforge-dev/ghostty-appimage`: not built by
  the Ghostty project (which publishes no Linux binaries). The version and
  GitHub's SHA-256 digest are pinned in `install/desktop.sh`; no signature or
  attestation is published; its CI verifies upstream's minisign on the source.

VS Code: `vscode/merge-settings.py` writes only the tracked keys into the user
settings file and refuses the keys other provisioning owns; extensions are
installed by id from the Marketplace through the `code` CLI.

Linux npm CLIs managed by mise (`dotfiles-clis.toml`, exact versions):

- `confluence-cli`: install scripts skipped.

Claude Code, Codex, Hunk and pi are release binaries through mise's `aqua:`
backend (checked against the aqua registry's checksums), not npm packages.

Global npm CLIs managed by mise (`.config/mise/config.toml`, exact versions):

- `@bitwarden/cli`: install scripts skipped.
- `@googleworkspace/cli`, `pinchtab`: install scripts allowed; they download
  the pinned release binary and verify its SHA-256 checksum.
- `tmux-ide`: install script allowed; it links the package's own workspace
  packages and restores executable bits.

## Secrets Handling

- Never store real secrets in this repo.
- Credentials live in the vault `~/.secrets.d` (`bin/secret`): sops dotenv files, values encrypted with
  age. On macOS the key is in the Secure Enclave (`age-plugin-se`, Touch ID or password per use); on Linux an
  age key file, mode 600. A recovery recipient's private key is kept offline.
- Nothing secret is exported in shell startup: values reach a command only through
  `secret run GROUP -- command`, decrypted into a pipe, never to disk. `secret ls` shows names only.
- `.bash_profile` loads the old `~/.secrets` only on a machine without a vault, and says so; it is meant to
  be imported (`secret import`) and deleted.
- AI coding agents start through `bin/agent-run` (aliases in `.bash_aliases`), which drops credential-like
  variables from their environment and sets `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`. It is a second layer: an
  agent running as you can still ask for `secret run`, which prompts you.
- `git-secret-scan` (gitleaks) runs before every commit and push and blocks when gitleaks is missing
  (`SKIP_SECRET_SCAN=1` opts out for one command; agents are denied it).
- `~/.bash_local` is for machine and project settings, not credentials.

## Supported Security Baseline

- Git commits/tags are signed when GPG is configured.
- Git credential helper is configured per-platform in `~/.gitconfig.local`.
- Tracked config should avoid personal identifiers and machine-specific secrets.

## Reporting a Vulnerability

Please report suspected vulnerabilities privately to the repository maintainer.

Include:

- affected file(s)
- reproduction steps
- expected vs actual behavior
- risk/impact assessment

Do not open public issues for unpatched vulnerabilities containing exploit details or secrets.

## PR Security Checklist

For pull requests touching installer logic, shell startup, git config, or secrets handling:

- [ ] No remote script execution (`curl | sh`, `wget | bash`, etc.).
- [ ] New downloads are pinned and verified (checksum/signature), or explicitly justified.
- [ ] New language package manager installs use explicit package names and are documented.
- [ ] New direct-download exceptions are listed in this file.
- [ ] No remote release version is resolved dynamically at install time.
- [ ] `./install.sh --dry-run` performs no writes or state mutations.
- [ ] No secrets, tokens, or machine-local credentials are introduced into tracked files.
- [ ] Machine-specific values are kept in local files (`~/.bash_local`, `~/.gitconfig.local`); credentials in the vault (`secret`).
- [ ] README/docs are updated when installer behavior or security assumptions change.
