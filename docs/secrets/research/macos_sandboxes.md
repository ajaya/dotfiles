# Sandboxes, containers and VMs for isolating AI coding agents on Apple Silicon macOS (as of Dec 2026)

Method note: roughly 25 searches/fetches on 2026-12-15. Official docs were fetched directly; GitHub star counts come from page captures that mostly show no date and no release data (marked). Secondary web-search summaries are marked "(search summary)" and should be re-verified before being quoted.

## 1. Built-in agent sandboxes (Claude Code, Codex, Gemini CLI, Copilot CLI)

### Takeaway
All four ship OS-level sandboxes (Seatbelt on macOS) that are good against accidents and weak against a hostile repo or prompt injection. Anthropic's own docs now say the Bash sandbox "isn't a security boundary" and recommend a container or VM for unattended or bypass runs. Sandboxes also do not hide environment variables, Keychain, or tools running outside the sandbox.

### Cited Findings
**Claude Code**
- Docs state: "Bash sandboxing isn't a security boundary. Anyone who can choose the commands Claude runs, for example through a malicious repository, can get around it." It recommends a container or VM to limit what Claude Code itself can reach. Sandboxing is off until turned on with `/sandbox`. — [Claude Code sandboxing](https://code.claude.com/docs/en/sandboxing)
- Defaults when on: writes limited to the start folder and a temp dir; network via a host-side proxy with an allowlist that starts empty; reads of "most files," including credential files such as `~/.npmrc` and `~/.kube/config`. Environment variables (for example `GITHUB_TOKEN`) are inherited. — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md)
- Credential deny list (macOS/Linux/WSL2, v2.1.341+): hides `~/.ssh` (except known_hosts and `*.pub`), `~/.aws`, `~/.config/gcloud`, `~/.azure`, `~/.okta`, `~/.vault-token`, Terraform credentials, `~/.gnupg`, and Claude's own sign-in token files. This applies only to sandboxed commands; the Read tool and unsandboxed retries can still read them. npm, gh CLI, Git-over-HTTPS, Docker and kubectl credentials stay readable; env vars, the macOS Keychain and keys in `~/.claude.json` are not covered. — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md)
- `permissions.blockReadsOutsideWorkingDirectories: true` (v2.1.257+) restricts reads in the home folder for sandboxed commands and Read/Grep. — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md)
- Runs outside the sandbox: built-in Read/Edit/Write/WebFetch tools, command hooks, local MCP servers, plugin LSP/monitors, statusline and `apiKeyHelper`, excluded commands, unsandboxed retries, `!` shell commands, commands run if the sandbox fails to start, and git commands run by features such as worktrees. — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md)
- Bypass mode: with `bypassPermissions`, a command to an unallowed host "connects with no prompt" and an unsandboxed retry "can run with no prompt." In `auto` mode the classifier decides. Docs say to always run `--dangerously-skip-permissions` sessions inside a container, VM or the sandbox runtime. The Bash sandbox alone "is not sufficient for fully unattended runs." — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md); [Choose a sandbox environment](https://code.claude.com/docs/en/sandbox-environments.md)
- The sandbox proxy filters by hostname, which leaves room for domain fronting. Sandboxed writes into `.git` can plant hooks that run unsandboxed on the next git run. — [Sandbox reference](https://code.claude.com/docs/en/sandbox-reference.md)
- `@anthropic-ai/sandbox-runtime` (`srt claude`) wraps the whole Claude Code process (tools, hooks, MCP) in Seatbelt; beta research preview; default-deny network. On macOS it needs no extra packages. — [Choose a sandbox environment](https://code.claude.com/docs/en/sandbox-environments.md)
- Known escapes (search summary, verify against advisories): CVE-2026-55607, a git-worktree path confusion that reached `~/.zshenv` and ran code unsandboxed on macOS, fixed in v2.1.163; CVE-2026-25725, `settings.json` injection (Linux bubblewrap), fixed in 2.1.2; CVE-2026-39861, symlink escape (published 2026-04-21); network sandbox bypasses reported by Aonan Guan, with sources disagreeing on timing and patching. Cymulate describes a "configuration-based sandbox escape" pattern that it says also affects Gemini CLI and Codex. — [GitLab advisory CVE-2026-55607](https://advisories.gitlab.com/npm/@anthropic-ai/claude-code/CVE-2026-55607/); [SecureLayer7 write-up](https://securelayer7.net/lab/cve-2026-55607-claude-code-git-worktree-sandbox-escape); [GitLab CVE-2026-25725](https://advisories.gitlab.com/npm/%40anthropic-ai/claude-code/CVE-2026-25725/); [GitLab CVE-2026-39861](https://advisories.gitlab.com/npm/@anthropic-ai/claude-code/CVE-2026-39861/); [SecurityWeek](https://www.securityweek.com/anthropic-silently-patches-claude-code-sandbox-bypass/); [Cymulate](https://cymulate.com/blog/the-race-to-ship-ai-tools-left-security-behind/)

**Codex CLI**
- Sandbox modes: `read-only`, `workspace-write`, `danger-full-access`. Network is off by default in `workspace-write` (`[sandbox_workspace_write] network_access = true` enables it). On macOS it uses the built-in Seatbelt framework with no extra setup. — [Codex sandboxing](https://learn.chatgpt.com/docs/sandboxing.md); [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security.md)
- Inside writable roots, `.git`, `.codex`, `.agents` and `.aws` stay read-only (recursive). — [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security.md)
- `--yolo` / `--dangerously-bypass-approvals-and-sandbox` disables both the sandbox and approvals. Full access = `danger-full-access` + `approval_policy = "never"`. Docs suggest a Dev Container when the container is your real boundary, and warn a malicious project can exfiltrate anything in the container, including Codex credentials. — [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security.md)
- Documented limits: the command network proxy does not filter web search, MCP, connectors, browser or model requests; the DNS-rebinding check is best-effort; `allow_local_binding`, `dangerously_allow_all_unix_sockets` and a global `*` allow widen the boundary. — [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security.md)
- `codex sandbox macos` lets you test commands under the profile (search summary). — [Codex docs index](https://developers.openai.com/codex/concepts/sandboxing.md)

**Gemini CLI**
- Enable with `-s`, `GEMINI_SANDBOX`, or `tools.sandbox`. macOS default is Seatbelt profile `permissive-open` (writes confined to the project, broad reads, network open). Profiles come in `-open` and `-proxied` network variants, with restrictive and strict variants. Docker/Podman use `ghcr.io/google/gemini-cli:latest` and mount the working dir at the same path; `SANDBOX_MOUNTS` adds read-only mounts. Docs say sandboxing "reduces but doesn't eliminate" risk. The docs page says Gemini CLI was replaced by Antigravity CLI on 2026-06-18 (page statement; not independently verified; check whether the Gemini CLI sandbox still receives updates). — [Gemini CLI sandbox docs](https://geminicli.com/docs/cli/sandbox/)
- Sandbox-escape reports covering Cursor, Codex, Gemini CLI and Antigravity exist; the BleepingComputer article returned HTTP 403, so details are unread. — [BleepingComputer (title only)](https://www.bleepingcomputer.com/news/security/cursor-codex-gemini-cli-antigravity-hit-by-sandbox-escapes/)

**Copilot CLI**
- Local sandboxing is off by default; enable per session with `/sandbox enable`. It is built on Microsoft's MXC layer, covers macOS, Linux and Windows 11, and (current release) isolates shell command execution only. Git and gh credentials are available inside the sandbox by default unless disabled. Public preview announced June 2026; a changelog dated 2026-10-07 says GA (the two sources conflict on status). `copilot --cloud` gives an ephemeral GitHub-hosted Linux sandbox. — [GitHub docs: about cloud and local sandboxes](https://docs.github.com/en/copilot/concepts/security-governance-and-network-settings/about-cloud-and-local-sandboxes); [GA changelog](https://github.blog/changelog/2026-10-07-local-sandboxing-for-github-copilot-now-generally-available/) (search summary)
- Docs say built-in file read/edit tools are checked in software, not by the OS; and a user can disable the sandbox for the session via `/sandbox disable` or a bypass prompt. — [Understanding local sandboxing](https://docs.github.com/en/copilot/concepts/security-governance-and-network-settings/understanding-local-sandboxing)

### Inferences
- A built-in sandbox on the developer's own account still leaves env vars, Keychain access (same user) and the Read tool / hooks / MCP outside the boundary. It complements, but does not replace, a separate user or VM.
- Because all four agents have a "full access" escape flag, the real control is which OS identity and filesystem the process runs as, not the agent's own flag.

### Gaps
- No verified information on how Copilot CLI "allow-all"/autopilot interacts with the sandbox.
- Gemini CLI YOLO-mode interaction with the sandbox not found in docs fetched.
- Codex macOS escapes: none verified.

## 2. Containers, microVMs and agent-box projects

### Takeaway
For strong isolation on Apple Silicon, the practical choices are Docker Sandboxes (`sbx`, microVM with a built-in credential-injecting proxy), a Lima/Tart/Apple `container` VM with minimal mounts, or the Anthropic devcontainer on Colima. Plain Docker containers (including Colima's default mounts) share more than a VM and do not protect credentials placed inside them.

### Cited Findings
- **Docker Sandboxes (`sbx`)**: standalone CLI (`brew install docker/tap/sbx`), replaces the deprecated `docker sandbox` Docker Desktop commands. Each sandbox is a microVM with its own kernel and private Docker Engine (agents can run Docker without touching the host daemon). Modes: direct mount (read-write workspace), clone mode (read-only mount, private clone), mountless. Outbound TCP goes through a host-side proxy with policy presets (Balanced, Locked Down); `sbx policy allow network <host>`. API keys are not stored in the VM; a host-side proxy injects auth headers. SSH agent forwarding is on by default, so processes inside can sign with it. Agent has sudo inside the VM. Docker markets agents running unattended with `--dangerously-skip-permissions` by default. Limitations: direct mount lets the agent modify hooks/CI files; clone mode still exposes untracked files such as `.env`; local stdio MCP servers run on the host. — [Docker isolation docs](https://docs.docker.com/ai/sandboxes/security/isolation/); [Get started](https://docs.docker.com/ai/sandboxes/get-started.md); [Docker product page via search](https://www.docker.com/products/docker-sandboxes/). Stars, license and release date not verified.
- **Anthropic devcontainer**: reference container with a default-deny iptables firewall (`init-firewall.sh`, needs NET_ADMIN/NET_RAW); described as "a working example rather than a maintained base image." Docs warn that with `--dangerously-skip-permissions` it does not stop exfiltration of anything inside the container, including `~/.claude` credentials; do not mount `~/.ssh` or cloud credential files; prefer repo-scoped or short-lived tokens. Needs Docker, so on macOS runs on Colima/Docker Desktop/OrbStack's Linux VM. — [Dev containers docs](https://code.claude.com/docs/en/devcontainer.md)
- **Apple `container` (macOS 26+, Apple silicon)**: each container runs in its own lightweight VM via the Containerization Swift package. Help Net Security (2026-07-07) reports 46,500+ stars and ~1,500 forks; a dev.to post dates v1.0.0 to 2026-06-09; the releases page shows 1.2.2 (undated; may not be latest). — [apple/container](https://github.com/apple/container); [Help Net Security](https://www.helpnetsecurity.com/2026/07/07/apple-container-open-source-linux-mac/); [dev.to](https://dev.to/trknhr/apples-container-just-hit-v100-mid). Credential and mount behaviour for agent use not researched.
- **Lima**: 22.7k stars (page capture, undated); latest release not shown. Default config mounts the entire home directory from the host; Lima's docs recommend limiting the mount to the project dir for AI agents. Lima v2.0 (Dec 2025) added features for secure AI workflows and v2.1 (Mar 2026) added experimental macOS guests and "enhanced AI agent safety." — [lima-vm/lima](https://github.com/lima-vm/lima); [CNCF Lima v2.0](https://www.cncf.io/blog/2025/12/11/lima-v2-0-new-features-for-secure-ai-workflows/); [CNCF Lima v2.1](https://www.cncf.io/blog/2026/03/25/lima-v2-1-macos-guests-and-enhanced-ai-agent-safety/); [Atomic Object walk-through](https://spin.atomicobject.com/lima-ai-coding-agent-sandbox/)
- **Colima** wraps Lima (Docker by default). Its FAQ says Docker bind mounts outside `/Users/$USER` need adding to the `mounts` section of `~/.colima/default/colima.yaml`; this implies the home directory is mounted by default (the FAQ does not state read-only or writable; default mode not verified). — [Colima FAQ](https://raw.githubusercontent.com/abiosoft/colima/main/docs/FAQ.md)
- **OrbStack**: per-machine isolation options (network isolation, SSH-agent forwarding toggle, explicit mounts) are documented; a third-party sample (phasesoftware/sandbox) uses OrbStack machines with one mounted folder. Note per that source: `--isolate-network` covers host and other machines, not the physical LAN. — [OrbStack isolated machines](https://docs.orbstack.dev/machines/isolated) (search summary)
- **Tart (VMs, macOS and Linux guests, Apple Virtualization framework)**: requires Apple silicon; FSL-1.1-MIT license (free for individuals; commercial use may need a license); Apple's macOS license limits to two additional macOS VMs per host. Secondary sources claim Cirrus Labs joined OpenAI in 2026 and the repo is now openai/tart (unverified). — [Tart search summary](https://github.com/tuist/tart); [ClodPod](https://github.com/webcoyote/clodpod)
- **Agent-box projects found**: ClodPod (runs Claude/Codex/Gemini/Cursor Agent in a macOS Tart VM), VibeBox (per-project micro-VM), mino (OrbStack + rootless Podman), vm4a, lynaghk/vibe, paulsmith/claude-sandbox, Dagger **container-use** (container plus git worktree per agent, delivered as MCP server; Apache-2.0; ~3.8k stars as of a 2026-02-23 directory snapshot). — [container-use](https://github.com/dagger/container-use); [ecosyste.ms snapshot](https://awesome.ecosyste.ms/projects/github.com%2Fdagger%2Fcontainer-use); [ClodPod](https://github.com/webcoyote/clodpod); [vibe](https://github.com/lynaghk/vibe)
- UTM, Vagrant, `claude-code-sandbox`, `sandbox-agent`, `cco`: not researched (no data).

### Inferences
- The strongest local option given the requirement "agents sometimes need Docker and local databases" is `sbx` (private Docker engine per sandbox) or a Lima/Tart VM running its own Docker, since neither exposes the host's Colima daemon. Giving an agent the host Docker socket (Colima) is effectively root-equivalent on the VM and read/write to anything mounted.
- Colima with home mounted would defeat the goal; restrict mounts to /opt/apps/<project> only.

### Gaps
- Star counts and release dates for `sbx`, ClodPod, VibeBox, mino, vibe, container-use (current) not verified.
- Apple `container` performance and agent credential patterns not covered; macOS 27 behaviour not checked.
- No benchmark data on Apple Silicon performance for any option; only qualitative (microVM/Virtualization framework is near-native CPU; file sharing via virtiofs is the usual bottleneck: not sourced).

## 3. Cloud / remote options (secrets handling only)

### Takeaway
Hosted agents keep git credentials outside the agent's VM through a proxy, and strip or isolate secrets to setup phases; this is the model local sandboxes try to copy.

### Cited Findings
- Claude Code on the web: in Anthropic-hosted environments, GitHub credentials stay encrypted server-side and never enter the VM; a GitHub proxy attaches them. "Network secrets" added to an environment are stored outside the sandbox and attached to matching requests after they leave the session. Self-hosted environments have no network secrets; git credentials are your responsibility. Uploading local repos leaves out uncommitted `.env`, `*.tfvars`, `id_rsa`, `*.pem`. — [Claude Code on the web](https://code.claude.com/docs/en/claude-code-on-the-web.md)
- Codex cloud (legacy doc section): setup phase has network and secrets; secrets are removed before the agent phase; agent phase offline by default. — [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security.md)
- Copilot: `copilot --cloud` uses an isolated ephemeral GitHub-hosted Linux environment (search summary). — [GitHub docs](https://docs.github.com/en/copilot/concepts/security-governance-and-network-settings/about-cloud-and-local-sandboxes)
- Docker offers cloud sandboxes with the same microVM model and `sbx move` between laptop and cloud (search summary). — [Docker](https://www.docker.com/products/docker-sandboxes/)

### Inferences
- The proxy-injects-credential pattern (Claude cloud, Docker `sbx`) is the same design in both; it is the main thing the local separate-user approach lacks.

### Gaps
- E2B, Daytona, Modal, Devin, GitHub Copilot coding agent secret handling not researched (budget).

## 4. Separate macOS user approach

### Takeaway
The approach is documented by community projects (SandVault, Hazmat, several blog posts) but not by Anthropic, OpenAI or Google. It is a sound defence against accidental reads of the developer's home, but weaker than a VM, and the pitfalls are mostly about ACLs, shared state and what is world-readable.

### Cited Findings
- No official Anthropic/OpenAI guide for a per-user setup was found; community guides create the user with `dscl` and use `sudo -u` plus ACLs for project folders (search summary; commands unverified). A feature request for running Claude Code as a restricted user is listed (status unclear). — [claudeissues.com #9102](https://claudeissues.com/issue/9102-feature-support-running-claude-code-as-a-different-more-restricted-user); [claudeissues.com #41505](https://claudeissues.com/issue/41505-feature-process-isolation-run-claude-code-as-a-separate-user-for-enforceable-too)
- **SandVault (sv2)**: separate macOS user per profile plus `sandbox-exec`; default policy reads most files but not other users' homes, `/Volumes` or `/Library/Keychains`; writes only to sandbox home, workspace, temp. Arm64 only; 471 stars, 34 forks, 855 commits (page capture, undated; no releases listed). Documented pitfalls: files copied from another user into the shared dir carry wrong ACLs and trigger keychain prompts (fix with `sv2 repair`); git "dubious ownership" for repos owned by another account; `swift`/`xcodebuild` fail due to nested sandboxing; no GUI apps; clipboard exfiltration via OSC 52; iOS simulator runs outside the sandbox profile and can reach SSH and `/Users/Shared`. Gives scoped access via `sv2 deploy-key` and `sv2 gh-token`. — [webcoyote/sandvault](https://github.com/webcoyote/sandvault)
- **Hazmat**: dedicated `agent` user, per-session Seatbelt, pf firewall rules and DNS blocklist, Kopia snapshots; optional Docker Sandbox mode. 186 stars, 1,279 commits (undated capture). Own limits: HTTPS exfiltration to new domains not fully solved; exact-match DNS blocklist; `/tmp` shared; `SSH_AUTH_SOCK` abuse and MCP env inheritance are "category-wide problems"; current-user mode is weaker than the dedicated-user boundary. Page does not discuss home perms, Keychain or TCC. — [dredozubov/hazmat](https://github.com/dredozubov/hazmat)
- Keychain: a dedicated user has its own login keychain, which depends on that user's login session; a developer reports that adding secrets to the keychain from a daemon user failed with error -61 (Apple forum, via search summary). — [Apple Developer Forums](https://developer.apple.com/forums/thread/657874) (search summary)
- TCC: grants are tied to the app's identity and path; without a grant, reads in protected folders fail silently with EACCES; an Apple forum post says on macOS 27 some operations are silently blocked with no prompt, and the user TCC DB has moved into a protected container (search summary, not verified first-hand). — [StepSecurity macOS doc](https://docs.stepsecurity.io/developer-machines/installation/script/mdm-deployment/macos); [Apple forums](https://developer.apple.com/forums/thread/834560)
- Claude Code refuses `--dangerously-skip-permissions` as root on macOS/Linux, so the agent must run as a non-root (standard) user anyway. — [Choose a sandbox environment](https://code.claude.com/docs/en/sandbox-environments.md)
- Community note: world-readable files in the developer's home remain readable to the other account (search summary; no primary source). Standard (non-admin) account is recommended so the agent cannot `sudo`.

### Inferences
- Home directory permissions default: not confirmed by any source found. From general macOS knowledge (unverified here), new user home dirs are 0755 on macOS, so other users can list and read world-readable files unless `chmod 700 ~` is set. Test with `ls -ld ~` and `sudo -u agent ls ~`. Worth tightening Documents/Desktop/Library (those are already 0700 by default on recent macOS; verify).
- Shared Homebrew: not sourced. Homebrew under /opt/homebrew is owned by the installing user; the agent user would be able to run binaries but not `brew install` unless group-writable; granting group write lets the agent modify binaries the developer runs, which is a privilege escalation path. Treat as a risk to test.
- ACL-shared project folders mean the agent can write files the developer later executes (git hooks, package scripts, `.envrc`, Makefiles). This is the same weakness Docker documents for direct-mount and Claude documents for `.git`. A VM with clone mode (or git push/pull between the two) removes it; ACL sharing does not.
- Network egress control is absent in a plain separate-user setup (Hazmat adds pf rules for this); the agent can exfiltrate whatever it can read, including its own API credentials.
- A separate user does isolate Keychain, `~/.ssh`, `~/.aws`, browser profiles and env vars structurally, which the built-in sandboxes only deny by list.

### Gaps
- No source found on Homebrew shared-prefix pitfalls, the 755 default, or `sandbox-exec` deprecation status (still works; Apple has marked `sandbox-exec` deprecated in man page for years; not re-verified for 2026).
- No Docker/Colima story for a non-primary macOS user (Colima/Docker socket per user) was found; each user would need its own Colima VM.
- Whether Anthropic's claudeissues #9102/#41505 were resolved is unknown.

## 5. Comparison summary (for the decision)

| Option | Isolation | Credentials in | FS sharing | Egress control | Setup |
|---|---|---|---|---|---|
| Built-in sandboxes (Seatbelt) | Per-command, same user; not a security boundary (Anthropic) | Inherits env, Keychain, many files | Whole home readable by default | Proxy allowlist (Claude, Gemini proxied), Codex off by default | Minimal |
| sandbox-runtime (`srt`) | Whole process, Seatbelt | Same user | Allow-lists | Default deny | Low |
| Separate macOS user (+ ACLs) | OS user boundary; shared kernel | None unless provisioned | ACL folders | None by default (pf if added) | Medium, many pitfalls above |
| SandVault / Hazmat | User + Seatbelt (+ pf in Hazmat) | Limited deploy key / gh token | Shared workspace | Hazmat pf; SandVault not stated | Low to medium |
| Docker `sbx` | microVM, own kernel and Docker | Proxy-injected | Direct / clone / mountless | Host proxy policy | Low |
| Dev container on Colima/OrbStack | Linux VM plus container | Env / volume; exfiltrable | Bind mount | Optional iptables firewall | Medium |
| Lima/Tart/UTM VM | Full VM | Manual | Chosen mounts (Lima default whole home!) | Manual | Medium to high |
| Apple `container` | Per-container VM, macOS 26+ | Manual | Chosen mounts | Not researched | Low to medium |
| Cloud sessions | Provider VM | Proxy-held | Repo clone/upload | Provider allowlist | None |

### Inferences
- A VM/microVM beats a separate user on isolation strength and on blocking planted-hook attacks (clone mode), and `sbx` additionally gives credential injection. The separate-user plan wins on zero VM overhead, native macOS toolchain (Xcode, Homebrew, GUI) and no file-sharing performance penalty, but needs pf/egress rules and careful ACL/hook hygiene to be comparable. A layered option: separate user plus Seatbelt (SandVault/Hazmat style) for macOS-native work, and `sbx` or Lima VM for autonomous/bypass runs that need Docker and databases.
