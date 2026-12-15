# Practitioner setups for keeping credentials from autonomous AI coding agents (2025-2026)

Method note: ~30 searches/fetches on 2026-12-15. Many sources are personal blogs, dev.to posts, HN threads, or vendor blogs; quality is mixed and flagged. Fetch summaries were produced by a small model; load-bearing claims should be re-verified at the URL before quoting.

## 1. Which patterns recur (VM/container, separate user, no secrets on machine, scoped tokens, secret-injecting proxy, op run, sops, git helpers, Touch ID, ssh-agent, Secretive)

### Takeaway
The dominant pattern is "agent never holds the secret": isolation (VM/container/separate user) plus either short-lived scoped tokens or a host-side proxy that injects credentials into outbound requests. Deny rules and env scrubbing are widely described as a floor, not a boundary. Runtime injection (`op run`, sops, dotenvx) is common but practitioners note it only helps if the agent is not the process that launches the app.

### Cited Findings
- Simon Willison (2025-10-22, talk at Claude Code Anonymous): YOLO agents with access to private code or env-var secrets are exposed to prompt injection (example: agent tricked into grepping env for GitHub tokens and posting them out). He calls sandboxing the only credible defense, says AI injection detection is unreliable, and notes Anthropic's sandbox-runtime uses `sandbox-exec` on macOS with a domain-allowlist proxy (and that sandbox-exec is deprecated). He prefers hosted sandboxes (Claude Code web, Codex Cloud, Jules). — [simonwillison.net](https://simonwillison.net/2025/Oct/22/living-dangerously-with-claude/)
- HN thread "Running Claude Code dangerously (safely)" (item 46690907, Jan 2026; exact date unverified): commenters describe VMs needing no added credentials (emilburzo), separate SSH key for agents (jillesvangurp), separate Unix user (andai, wasting_time), bubblewrap/Landlock/dnsmasq DNS allowlist (runekaagaard), devcontainer + egress allowlist (molson8472), mitmproxy (asabla), a Lima VM with repo copied in and rsynced back (nunez), snapshot-and-diff VM (embedding-shape). Touch ID/Keychain did not come up in the first 100k chars read. — [HN](https://news.ycombinator.com/item?id=46690907)
- HN thread "Using proxies to hide secrets from Claude Code" (item 46605155, ~Jan 2026, article from joinformal.com): dtkav built "agent-creds" (Envoy MITM proxy + macaroons scoped by endpoint/time); TheRoque uses sops+age but notes temp files and editor AI features can read decrypted values; data-ottawa uses `op run` with output masking but reports the model distrusts masked values; ekidd advises treating agents like short-term contractors with own accounts and branch protection. Key critique from grepular: "If the AI can use it, it can read it" - proxies must restrict destination URLs or the model can have the secret echoed back. — [HN](https://news.ycombinator.com/item?id=46605155)
- Rebecca Deprey (2026-11-21) compares approaches: gitignore, agent exclusions, runtime injection (`op run`), encrypted env (dotenvx), brokers/delegated tools, workload identity. Her point: keeping a secret out of git, out of model context, and away from agent actions are three separate goals. Runtime injection leaks if the agent launches the app; encrypted env fails if the key is readable. Recommended minimum: fake/scoped dev credentials, production creds entirely outside the agent's environment, test with a fake credential. — [rebeccamdeprey.com](https://rebeccamdeprey.com/blog/how-ai-coding-agents-handle-secrets)
- DevelopersDigest (2026-10-09, author unnamed; tested Claude Code v2.1.295 with fake keys): deny rule blocked `cat` but not a Python one-liner reading the same file; scrub (`CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1`) keeps `GITHUB_TOKEN`/`GH_TOKEN` and misses innocuously named secrets; sandbox wraps only shell commands (Read tool, hooks, local MCP servers, status line run outside it); `.claudeignore` has no effect; Codex `ignore_default_excludes` defaults to true so KEY/SECRET/TOKEN vars pass through. Minimum: refs in `.env` resolved per command via `op run`/Doppler/Infisical; deny rules as floor; env scrub; wrap individual commands not the agent (running the agent under `op run` puts every secret in its env); gate `Bash(op *)` behind approval; managed settings. — [developersdigest.tech](https://www.developersdigest.tech/blog/keep-secrets-away-from-ai-coding-agents-2026)
- Patrick McCanna (2026-01-09, upd. 01-14): primary recommendation is a separate OS user (`sudo -u claude claude`) with secrets chmod 600 owned by you; calls deny rules "a lock that keeps honest people honest"; notes the `claude` user can still read anything world-readable. Post has typos/gaps (macOS dscl commands). — [patrickmccanna.net](https://patrickmccanna.net/keeping-secrets-from-claude-code/)
- Martin Paul Eve (2026-04-19, upd. 09-06): colleague's Claude (via Cursor) read `.env` despite AGENTS.md telling it not to. Eve rejects deny rules (bypassable by script/pipe chain) and file perms (breaks test runs; would need separate user) and uses 1Password Environments: virtual `.env` mount that never touches disk, each access needs authorization (YubiKey touch). Remaining risk: confusing a legit prompt with one from a sub-agent. — [eve.gd](https://eve.gd/2026/04/19/claude-code-can-consume-transmit-and-compromise-your-env-files-even-if-you-tell-it-not-to/)
- Phil Haack (2026-07-20): git commit signing with Secretive/Secure Enclave keys; recommends "Requires Authentication" because without it the enclave signs silently for any process running as the user. His Mac runs Claude Code in worktrees while he is away; Touch ID prompts appear on the main Mac, so he built a stable agent-socket symlink so approval happens on whichever remote device he holds (Watch/iPad). For unattended runs he commits with `--no-gpg-sign` and re-signs later. This is the only Secretive-plus-agent practice found. — [haacked.com](https://haacked.com/archive/2026/07/20/remote-commit-signing/)
- Vercel (vendor, snippet only, not fetched): "credentials brokering" where a firewall injects the auth header for a configured domain so the secret never enters the sandbox; Docker sbx similar (host-side proxy injects auth). — [Vercel](https://vercel.com/i/claude-code-dangerously-skip-permissions)
- Claude Code sandbox `sandbox.credentials` mask + `injectHosts` placeholder swapping; requires `network.tlsTerminate`; honored only from user/managed/`--settings` config (second-hand, via DevelopersDigest above; Anthropic docs not fetched).

### Inferences
- Our design (1) sops+age SE vault and (5) deny+scrub sit in the "runtime injection + floor" tier; community consensus is that this tier alone fails if the agent can run arbitrary code as the same user (Python one-liner, process env inspection). Items (3) separate user and (4) broker are the pieces practitioners say actually add a boundary.
- Per-command wrapping (`secret run GROUP -- cmd`) matches the "wrap the command, not the agent" advice; the open risk is the agent invoking `secret run` itself, which is why practitioners gate the secret CLI behind approval (our item 4 covers this).
- Haack's "Requires Authentication" note maps directly onto our Touch ID-per-decrypt choice: SE keys without user presence are usable silently by any same-user process.

### Gaps
- No Reddit (r/ClaudeAI, r/ChatGPTCoding) threads retrieved; not found via search, direct Reddit fetch not attempted.
- Dotfiles repos with agent hardening not located beyond SandVault and the hartphoenix gist.
- Few first-person accounts from Anthropic/OpenAI engineers; only a Boris Cherny HN comment (see Q3).
- `ssh-add -c` / ssh-agent confirm with agents: no practitioner write-up found.

## 2. Anyone using age-plugin-se or Secretive with agents; lease/approval brokers; Seatbelt profiles and Keychain

### Takeaway
No one was found combining age-plugin-se with an agent. Approval/lease brokers exist but are young, tiny, and mostly 1Password- or Keychain-backed; none found with phone approval. Seatbelt wrappers are common but usually either block Keychain or allow it so credential helpers work.

### Cited Findings
- age-plugin-se (Remko Tronçon): Secure Enclave age plugin, presented at FOSDEM 2025; `sopsy` wraps sops+age+age-plugin-se. Searches combining it with Claude Code/agents returned nothing. — [github](https://github.com/remko/age-plugin-se), [FOSDEM 2025](https://fosdem.org/schedule/event/fosdem-2025-4159-age-plugin-se-building-a-lean-cross-platform-cryptography-tool)
- Agent Secret, Oleksiy Kovyrin (2026-06-04): local macOS approval broker over 1Password. Motivation: Touch ID prompt does not say which agent/secret/why. Agent requests a specific command + secret refs + reason; native prompt shows command, cwd, account, refs; project profile declares reason, TTL (example 10 min), env-var-to-ref map; `agent-secret exec --profile`. Limits: macOS-only, 1Password-only, single exec not long sessions, no secret writes. Used daily by his team. Closest analogue to our lease broker (item 4). Author attribution inferred from the URL domain; confirm. — [kovyrin.net](https://kovyrin.net/2026/06/04/agent-secret/)
- Passka (IchenDEV, GitHub, undated, 0 stars, 3 commits): macOS Keychain-backed broker; agents get leases (scope: hosts/methods/path prefixes snapshotted) and proxied results, never raw keys; audit log of authorizations/denials/revocations; humans grant per-agent access via CLI `account allow`; no per-request approval prompt. Unsigned/unnotarized. Low maturity. — [github](https://github.com/IchenDEV/passka)
- IETF Internet-Draft "Credential Broker for Agents" (CB4A), draft-hartman-credential-broker-4-agents-00, March 2026: short-lived, scoped, auditable proxy credentials; human approval (HITL/MFA) still needs a person (search-summary level). — [ietf.org](https://www.ietf.org/archive/id/draft-hartman-credential-broker-4-agents-00.html)
- claude-sops (4rdii, GitHub, undated, 1 star): tier 1 sops/age decrypt at runtime (secret visible to model/provider); tier 2 local proxy on localhost:9999 injects secrets so model sees only responses; hooks to detect leaked tier-2 values. README concedes tier 1 exposes secrets to the provider. — [github](https://github.com/4rdii/claude-sops)
- heucat: keeps Hermes Agent API keys behind Touch ID (search snippet only; unverified). — [github](https://github.com/iacker/heucat)
- sshenc (GoDaddy): Secure Enclave SSH keys with `--require-user-presence` and a git wrapper (snippet only). — [github](https://github.com/godaddy/sshenc)
- SandVault (Code of Honor, undated, 2026): separate macOS user + sandbox-exec for agents; page does not explain Keychain handling. — [codeofhonor.com](https://www.codeofhonor.com/projects/sandvault/)
- Kohki Makimoto "claude-sandbox" and paulsmith/claude-sandbox: sandbox-exec wrappers for `--dangerously-skip-permissions`, restrict writes; sandbox-exec deprecated since macOS 14 but still working per a June 2025 note. — [dev.to](https://dev.to/kohkimakimoto/claude-sandbox-yet-another-sandboxing-tool-for-claude-code-on-macos-o6n), [github](https://github.com/paulsmith/claude-sandbox)
- bkircher/seatbelt: allows Keychain by design so git/AWS credential helpers work without the agent seeing raw tokens (via search summary only). — [github](https://github.com/bkircher/seatbelt)
- hartphoenix gist (March 2026): recommends storing GitHub PAT in macOS Keychain and fetching at launch; says Claude's sandbox blocks Keychain access and `security find-generic-password` is hard-denied; `gh` excluded from sandbox so runs with no network restriction. — [gist](https://gist.github.com/hartphoenix/698eb8ef8b08ad2ce6a99cf7346cd7cc)
- Trail of Bits publishes a seatbelt-sandboxer skill (test with `sandbox-exec -f ... -D HOME=...`, confirm `~/.ssh/id_rsa` reads fail). — [trailofbits.com](https://trailofbits.com/skills/seatbelt-sandboxer/)

### Inferences
- The "TTL lease + per-request context shown at approval" idea is independently validated by Kovyrin's design; our differentiators (action scripts, phone approval, sops/SE backend) were not found elsewhere. Treat as novel but unverified (absence of evidence).
- The Keychain dilemma is real: practitioners either deny it in the sandbox (secrets via env at launch) or allow it for helpers. A separate macOS user has its own login keychain, which sidesteps the question (inference, not stated by a source).

### Gaps
- No evidence of anyone running age-plugin-se with agents, or using `ssh-add -c`.
- No phone/push approval broker found.
- Anthropic's actual Seatbelt profile Keychain behavior not confirmed from primary docs.

## 3. Failure stories and mitigations (.env reads, transcripts, shell snapshots, git pushes)

### Takeaway
Transcripts are the most under-appreciated leak path: secrets enter session JSONL via tool output, pasted tokens, Read of .env, and file writes, and are retained by default (30 days in Claude Code). Community tools scrub after the fact; only rotation truly fixes it. Agent settings and chat logs have leaked secrets on GitHub at scale.

### Cited Findings
- rentierdigital (dev.to, 29 April, year unstated but references March/April 2026): audit of `~/.claude` (5,904 files, 1.1 GB, 12 months) found ~600 plaintext credentials in 171 files. Five entry paths: Bash output, pasted tokens, Read of .env, file writes (also duplicated in file-history), model echoing. Built PreToolUse Bash hook (ask), UserPromptSubmit blocker, SessionEnd scrubber (SHA-256 fingerprints, atomic writes), daily 04:00 cron sweep; no pre-scrub backups. Gaps: unprefixed secrets, obfuscated commands. — [dev.to](https://dev.to/rentierdigital/i-spent-25-years-avoiding-malware-claude-code-stored-600-of-my-secrets-anyway-3e2j)
- Backslash Security: ~3 in 4 secrets in agent session history came from the agent's own work, ~1 in 10 typed by the user (search snippet only; page returned 403; unverified). — [backslash.security](https://www.backslash.security/blog/secrets-in-ai-agent-session-history)
- Vincent Schmalbach (2026-11-09): Claude transcripts at `~/.claude/projects/<proj>/<session>.jsonl`, prompt history `~/.claude/history.jsonl`; Codex `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl`. `cleanupPeriodDays` default 30, min 1. Persistence off via `CLAUDE_CODE_SKIP_PROMPT_HISTORY`, `claude -p --no-session-persistence`, or SDK `persistSession:false`. Page does not mention Codex `shell_snapshots`. — [vincentschmalbach.com](https://www.vincentschmalbach.com/where-claude-code-and-codex-store-session-transcripts-and-how-to-keep-secrets-out-of-them/)
- Open-source scrubbers: agentsweep (PyPI), shhh (covers Claude, Codex, opencode, Gemini); docs say redaction limits sharing blast radius, rotation is the fix. — [agentsweep](https://pypi.org/project/agentsweep/), [shhh](https://github.com/trananhhh/shhh)
- Feature requests for write-time redaction of session logs (#50014, #63593 via claudeissues.com); outcome unverified. — [#50014](https://claudeissues.com/issue/50014-feature-secret-scrubbing-and-rotation-for-session-logs-claude-projects-jsonl), [#63593](https://claudeissues.com/issue/63593-security-built-in-secret-redaction-at-jsonl-write-time-in-claude-projects)
- Apiiro report on HN (item 50407882; date not shown, 629 points): "Don't Ask Again" permission led to passwords in 1,122 public GitHub files (headline only; methodology not read). Boris Cherny (Claude Code team) in thread: `settings.local.json` is auto-gitignored; recommends auto mode and host-side secret scanning; admits Claude Code has not historically scrubbed secrets; points to `/sandbox` and sandbox-runtime. Many commenters skeptical of auto mode and approval fatigue. — [HN](https://news.ycombinator.com/item?id=50407882)
- Cybernews: secrets exposed on GitHub via AI agent chat logs (snippet only). — [cybernews](https://cybernews.com/security/ai-agents-leaking-secrets-on-github/)
- Supply-chain worm "Mini Shai-Hulud" (dev.to, ~May-June 2026; unverified secondary account) persisted via a SessionStart hook in `.claude/settings.json`; targeted AWS, GitHub, Vault, k8s creds. Advice: short-lived tokens, monitor `.claude/settings.json`. — [dev.to](https://dev.to/kkierii/i-gave-claude-code-the-keys-so-did-a-worm-34a4)
- hartphoenix gist (Mar 2026): global gitleaks pre-commit and pre-push hooks; deny `git commit --no-verify`/`-n` so the agent cannot skip them; `.gitignore`-edit then stage-and-push injection chain; deny rules are "friction, not a boundary" (CVE-2025-66032 bypasses, interpreter wrapping, `dangerouslyDisableSandbox`); VS Code extension may ignore settings.json. — [gist](https://gist.github.com/hartphoenix/698eb8ef8b08ad2ce6a99cf7346cd7cc)

### Inferences
- Assume transcripts will contain whatever the agent ever saw; the only robust control is the agent never seeing plaintext (output of `secret run` must not echo secrets) plus short TTL/rotation.
- Hooks + gitleaks with `--no-verify` denied is the commonly cited deterministic git-side control.

### Gaps
- Codex `shell_snapshots` retention of secrets: no source found.
- Whether Claude Code now redacts at write time: unverified.
- Apiiro and Backslash primary pages not fully read.

## 4. Consensus: minimum viable vs overkill

### Takeaway
Experienced voices converge on: (a) run yolo only where blast radius is bounded (VM/container/separate user/hosted sandbox); (b) keep real credentials out of that environment, via proxy injection or short-lived scoped tokens; (c) treat deny rules/env scrub/instructions as friction only; (d) add secret scanning on commit/push and on the host. Per-secret human approval brokers are a minority, emerging practice.

### Cited Findings
- Willison: sandboxing is the only credible defense; credentials that never enter the sandbox cannot be exfiltrated. — [simonwillison.net](https://simonwillison.net/2025/Oct/22/living-dangerously-with-claude/)
- Deprey and DevelopersDigest minimums as in Q1 (fake or scoped dev creds, production outside the agent, wrap commands, gate secret CLIs). — [Deprey](https://rebeccamdeprey.com/blog/how-ai-coding-agents-handle-secrets), [DevelopersDigest](https://www.developersdigest.tech/blog/keep-secrets-away-from-ai-coding-agents-2026)
- hartphoenix claims a deny list + sandbox + bypassPermissions covers ~80% of documented risk (author's own estimate, unverified). — [gist](https://gist.github.com/hartphoenix/698eb8ef8b08ad2ce6a99cf7346cd7cc)
- McCanna: OS-level separation is more deterministic than deny rules. — [patrickmccanna.net](https://patrickmccanna.net/keeping-secrets-from-claude-code/)
- Eve: deny rules insufficient; per-access hardware authorization is his choice, though he is unsure if it is excessive. — [eve.gd](https://eve.gd/2026/04/19/claude-code-can-consume-transmit-and-compromise-your-env-files-even-if-you-tell-it-not-to/)
- Dissent/overkill signals: keepamovin (HN 46605155) calls the AI-vendor data threat overblown; Havoc (HN 46690907) uses LXC only to avoid accidental deletion; Willison says most of his work is open source or research code, so he uses lighter controls there. — [HN 46605155](https://news.ycombinator.com/item?id=46605155), [HN 46690907](https://news.ycombinator.com/item?id=46690907), [Willison](https://simonwillison.net/2025/Oct/22/living-dangerously-with-claude/)

### Inferences
- Our five layers exceed the typical minimum. By community reasoning the highest-value pieces are (3) separate user and (4) brokered, TTL-bound, destination-aware release; (1), (2), (5) are hygiene.
- Candidate overkill: per-decrypt Touch ID for low-value dev tokens, where scoped short-lived tokens suffice.
- Egress control (domain allowlist) is the trifecta leg practitioners stress most; our list of five does not mention it. Flag for the report writer.

### Gaps
- No quantitative evidence of which controls prevent real incidents; all claims are practitioner opinion.
- Reddit and conference-talk coverage thin (only Willison's talk).
