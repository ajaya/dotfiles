# Credential brokers, secret-injecting proxies and human-approval tools for AI coding agents (as of 2026-12-15)

Method note: GitHub stars, license, last push and latest release were pulled directly from the GitHub API/gh CLI on 2026-12-15 ("verified"). Feature descriptions come from READMEs/vendor docs fetched via a summarizer, so treat them as vendor-stated, not independently tested. Nearly all ecosystem coverage is vendor blogs or dev.to; I found no Hacker News/Lobsters threads or independent security reviews (see Gaps).

## 1. Which tools inject credentials at the network/proxy layer so the agent never holds the token?

### Takeaway
Two serious open-source options exist: Infisical Agent Vault (MITM HTTPS proxy, ~2.6k stars) and OneCLI (gateway with per-tool "needs approval", ~3.7k stars, Apache-2.0). Both are HTTP-only, so they cover API tokens but not SSH keys, cloud CLIs that sign requests locally, or "run script with secret" actions. Tailscale Aperture is the same idea but for LLM provider keys and MCP/HTTP connectors inside a tailnet. None use a Unix-socket peer-uid model.

### Cited Findings
- **Infisical Agent Vault** — HTTP credential proxy and vault for agents (Claude Code and others). Verified: 2,645 stars, last push 2026-12-15, latest release v0.40.2 (2026-10-22), GitHub license field shows NOASSERTION. — [GitHub](https://github.com/Infisical/agent-vault)
  - Launched 2026-04-22 as a "research preview"; terminates TLS using a local CA the agent environment must trust, strips any credentials the agent attached, injects the real one from an encrypted store, re-opens TLS upstream. Blog admits `HTTPS_PROXY` only guides compliant clients, the agent can unset it, so the network must also block direct egress. Request logs record time/endpoint/status/latency, not bodies or query strings. No approval flow described. Post does not mention macOS. — [Infisical blog](https://infisical.com/blog/agent-vault-the-open-source-credential-proxy-and-vault-for-agents)
  - README: proxy on port 14322; agents get a session token (`AGENT_VAULT_TOKEN`), persistent or short-lived minted tokens; macOS (Intel/ARM) and Linux install script, Docker; SQLite default; MIT except an `ee` directory needing an Infisical license; `unmatched_host_policy=deny` egress mode. The fetched README text also contained an odd line saying it is "no longer recommended for new setups" and pointing elsewhere; this conflicts with the repo being active, so it is unresolved (may be a legacy README section). — [README](https://raw.githubusercontent.com/Infisical/agent-vault/main/README.md)
- **OneCLI** — open-source vault + gateway "for the keys your AI agents use". Verified: 3,695 stars, Apache-2.0, last push 2026-12-14, release v3.4.0 (2026-12-13). — [GitHub](https://github.com/onecli/onecli)
  - Gateway attaches keys to outbound requests; `onecli attach` writes proxy settings; self-host via Docker/Helm (dashboard on localhost:10254 on macOS); secrets are write-only (no API route returns them). Per-tool permissions: always allow / needs approval (request waits up to 3 minutes, not sent if nobody answers) / never. Agent sessions are tokens scoped to services with an end date; `onecli run --vault X -- cmd`. README does not state how TLS interception/CA works and gives no per-request audit detail. YC-backed; hosted OneCLI Cloud adds SSO and shared vaults. — [README](https://raw.githubusercontent.com/onecli/onecli/main/README.md), [YC launch](https://www.ycombinator.com/launches/RoJ-onecli-your-ai-agents-shouldn-t-be-holding-raw-secrets)
- **AgentSecrets** (The-17) — local HTTP proxy, agent references a key name, proxy injects at transport layer (bearer/header/query/basic/JSON body/form), response redaction, SSRF protection, per-agent allow/deny, SHA-256 hash-chained proxy log, OS keychain with binary-hash "Keychain-Auth". Verified: 205 stars, MIT, last push 2026-12-11, v3.4.0. "Interactive approval flow" mentioned but not detailed. Python SDK only. — [GitHub](https://github.com/The-17/agentsecrets), [README](https://raw.githubusercontent.com/The-17/agentsecrets/main/README.md)
- **nono** (always-further) — agent sandbox/runtime security with credential proxy ("phantom tokens", keys injected outside the sandbox, per-tool credential policy e.g. `aws` yes, `curl` no) and tamper-evident audit. Verified: 5,348 stars, Apache-2.0, release v0.83.0, pushed 2026-12-15; macOS via Homebrew. It is primarily a sandbox (out of scope), noted for its proxy feature; no approval feature seen in README. — [GitHub](https://github.com/always-further/nono), [README](https://raw.githubusercontent.com/always-further/nono/main/README.md)
- **Kontext CLI** (kontext-dev/kontext-cli) — wraps coding agents; swaps placeholders for short-lived tokens via RFC 8693 token exchange; static keys injected into runtime env in memory; streams per-tool-call audit. Verified: 234 stars, MIT, v1.26.0 (2026-12-01), pushed 2026-12-14. Backend is operated by Kontext (self-hosting not mentioned); at article time server-side deny enforcement was not finished. Brew install. — [GitHub](https://github.com/kontext-dev/kontext-cli), [dev.to](https://dev.to/kontext/i-built-a-credential-broker-for-ai-coding-agents-in-go-593a)
- **keyshroud** (dinhkarate) — hides keys from Claude Code/Codex/Cursor/Gemini CLI etc. with masked output (`<redacted:NAME>`), MCP server and hooks; backends include local encrypted vault, Vaultwarden, Vault, Infisical, 1Password. 6 stars, MIT, pushed 2026-12-10. Hook/masking approach, not a network proxy; small. — [GitHub](https://github.com/dinhkarate/keyshroud)
- **Tailscale Aperture** — AI gateway inside a tailnet; holds provider API keys and adds them per request; clients authenticate by Tailscale identity; connectors proxy remote MCP servers/HTTP APIs; logs user/model/tokens and full request captures with retention and SIEM export; "tailnet connector" device creation needs approval of a single-use key. Timeline per Tailscale blog: private alpha Jan 2026, self-serve Mar 2026, GA post dated 2026-08-26. Closed-source product; docs do not clearly say self-hosted vs hosted. Not an open-source option. — [docs](https://tailscale.com/docs/aperture/what-is-aperture.md), [GA blog](https://tailscale.com/blog/aperture-ga), [WorkOS writeup](https://workos.com/blog/tailscale-ai-gateway-agents-identity)
- Small/early items seen on GitHub search (all <=3 stars, not evaluated): SarutobiSasuke8/credential-broker-mcp (3 stars, pushed 2026-12-14), VortexNYC/veil (0), skarard/openclaw-auth-proxy (2). — [credential-broker-mcp](https://github.com/SarutobiSasuke8/credential-broker-mcp)
- Caveat repeated by sources: hiding the secret does not limit what the agent can do through the proxy; the proxy is a single point of trust/availability. — [DEV search summary sources](https://dev.to/th3chris/how-ai-agents-leak-your-credentials-and-how-to-stop-it-124k), [JumpCloud](https://jumpcloud.com/it-index/what-is-a-brokered-credential-for-agent-resource-access)

### Inferences
- Agent Vault/OneCLI map to the "agent never sees token" half of secretd for HTTP APIs only; they would not replace the "action script with secret" path (ssh, aws, git push over ssh, database CLIs).
- Both require the agent to trust a CA and honor proxy env vars; with bypass-mode agents, enforcement needs a pf/egress rule for the `agent` macOS user, which neither ships (Agent Vault itself says so).
- Agent Vault's license is ambiguous (GitHub NOASSERTION, README says MIT plus `ee`); check LICENSE before adopting.

### Gaps
- Could not confirm Agent Vault's CA generation details, or whether OneCLI intercepts TLS (README silent).
- No Cloudflare/Fly-style token-proxy open-source project found in this pass.
- Nothing tested hands-on; macOS behavior of both is README-level only.

## 2. MCP servers/gateways with secret access or tool execution plus human-in-the-loop approval

### Takeaway
A cluster of very young (0-20 star) local MCP brokers does exactly "action instead of secret + approval": mcp-warden, s-gw, Opaque, passkey-mcp, kovra-mcp. mcp-warden and s-gw are the closest functional matches to secretd's action model; all are single-developer projects with early-preview caveats. Enterprise MCP gateways (Natoma, Arcade) are hosted/commercial.

### Cited Findings
- **mcp-warden** (ermoluk) — verified 16 stars, Apache-2.0, v0.6.2 (2026-12-07). Agent calls `proxy_http`/`ssh_exec`/`sftp_transfer`/`db_query` over stdio with a named preset; server injects secret from OS keychain and returns only the result. Sensitive presets prompt: native dialog on macOS/Windows, desktop notification on Linux, or Telegram message on any OS; time-boxed approval windows up to 86400 s; `/lock` kill switch; `preset grant/revoke`. Audit: append-only SQLite, hash-chained, anchored in keychain, `audit verify`. README does not mention Touch ID; does not describe agent authentication (stdio child of MCP client, so no peer identity); `get_secret_for_env` hands a secret to a child process with mandatory approval. macOS binaries not notarized. — [GitHub](https://github.com/ermoluk/mcp-warden), [README](https://raw.githubusercontent.com/ermoluk/mcp-warden/main/README.md)
- **s-gw** (sgateway) — verified 16 stars, Apache-2.0 for TypeScript parts (the compiled Rust execution core is proprietary), v0.1.22 (2026-10-06), pushed 2026-12-12. Agent receives a typed handle (`s-gw:credential:prod-readonly`) and names a command; after approval s-gw runs the command locally with the credential injected only into that child process, and rewrites returned output with handles. Approve once / time window / login session. macOS native app + menu-bar helper + Keychain is primary platform; unsigned DMG. Early preview, no independent audit. How the agent is identified is not stated. — [GitHub](https://github.com/sgateway/s-gw), [README](https://raw.githubusercontent.com/sgateway/s-gw/HEAD/docs/integrations.md)
- **Opaque** (opaque-dev/opaque, mirrored at kcirtapfromspace/opaque) — verified 2 stars, Apache-2.0, v0.6.0 (2026-09-27). Approval-gated broker: approval tied to an exact manifest, expiry and action limit; supports CLI and MCP; Touch ID (LocalAuthentication) on macOS and polkit on Linux per its blog. README states default same-user setup does not isolate broker custody from the agent's OS user and recommends a dedicated broker identity (same idea as secretd's separate `agent` user). Tests use synthetic providers; native approval ceremony not qualified on a live host. — [GitHub](https://github.com/opaque-dev/opaque), [README](https://raw.githubusercontent.com/kcirtapfromspace/opaque/main/README.md), [blog](https://kcirtapfromspace.github.io/opaque/blog/why-we-built-opaque)
- **passkey-mcp** (TheNickSanchez) — verified 0 stars, MIT, v0.11.0 (2026-12-02), pushed 2026-12-14. Keychain-stored secrets injected as env vars, gated by Touch ID/system auth prompt. Secrets reach a child process env (not action-only). — [GitHub](https://github.com/thenicksanchez/passkey-mcp)
- **kovra-mcp** (PyPI) — macOS Touch ID via Keychain, keeps high-sensitivity plaintext out of model context; I could not map it to a GitHub repo (the "Bersulang/kovra" hit is an unrelated worktree tool). Maturity unverified. — [libraries.io](https://libraries.io/pypi/kovra-mcp)
- **fnox MCP** (jdx/fnox) — a general secret manager with an MCP guide; 2,489 stars, v1.53.0; out of scope as general manager, noted only. — [GitHub](https://github.com/jdx/fnox)
- **Arcade.dev** — MCP framework (ArcadeAI/arcade-mcp, verified 1,119 stars, MIT, pushed 2026-12-15, no GitHub releases) plus commercial hosted runtime for just-in-time OAuth, token vault and audit; tokens are kept from the LLM; proposed URL elicitation (out-of-band browser auth) into MCP. Runtime is not self-hostable open source as far as found. — [GitHub](https://github.com/ArcadeAI/arcade-mcp), [PyPI](https://pypi.org/project/arcade-mcp/)
- **Composio** — verified ComposioHQ/composio 31,606 stars, MIT, pushed 2026-12-15; hosted tool/auth platform for agents (not researched in depth). — [GitHub](https://github.com/ComposioHQ/composio)
- **Natoma** — managed MCP gateway with RBAC, identity mapping, credential management and audit; short-lived scoped credentials per its own guide; Natoma page banner says it is "joining forces with Snowflake". Commercial. — [Natoma](https://natoma.ai/blog/mcp-gateway-enterprise-guide)
- 1Password argues MCP's server-based delivery cannot meet its bar for secrets. — [1Password blog](https://blog.1password.com/where-mcp-fits-and-where-it-doesnt)

### Inferences
- Closest design matches to secretd's "action-instead-of-secret + approval": s-gw (handle + approved command, macOS-first) and mcp-warden (presets, hash-chained audit, Telegram/native approval). Opaque shares the dedicated-broker-identity recommendation.
- The MCP-over-stdio transport in mcp-warden means no peer-uid check; secretd's Unix-socket peer auth is stronger in that respect for a shared-machine `agent` user.
- MCP is the agent-visible surface; a bypass-mode agent can still read files or env, so these tools only help if the `agent` user cannot reach the keychain (Opaque and s-gw docs both state they do not stop a compromised OS account).

### Gaps
- No evidence of larger, independently reviewed MCP approval gateways in the open-source space; all above are <20 stars.
- kovra-mcp source repo not located.
- Did not test whether approvals can be forged by an agent running as the same GUI user (dialog spoofing/auto-click via accessibility).

## 3. Touch ID / passkey / mobile push / out-of-band approval on macOS

### Takeaway
Native macOS dialog or Touch ID approval exists in mcp-warden (dialog), Opaque and passkey-mcp (Touch ID); Telegram push in mcp-warden. No project found with Home Assistant actionable-notification approval or ntfy-style phone push built for agents; standards-based phone approval (CIBA) exists in Auth0/Twilio for enterprise.

### Cited Findings
- mcp-warden: native macOS dialog, Telegram approval on any OS, time windows, `/lock` kill switch. — [README](https://raw.githubusercontent.com/ermoluk/mcp-warden/main/README.md)
- Opaque: Touch ID via LocalAuthentication; polkit on Linux. — [blog](https://kcirtapfromspace.github.io/opaque/blog/why-we-built-opaque)
- passkey-mcp: Touch ID or system auth prompt (honors sudo PAM config). — [GitHub](https://github.com/thenicksanchez/passkey-mcp)
- OneCLI: "needs approval" holds the request up to 3 minutes for someone with vault access (via dashboard; mechanism of delivery not detailed). — [README](https://raw.githubusercontent.com/onecli/onecli/main/README.md)
- aiSecurityWarden and "agent_vault" (loonshoot) MCP servers send approval requests to a phone or browser; listings only, maturity unverified. — [mcpservers.org](https://mcpservers.org/servers/aisecuritywarden-mcp), [Glama](https://glama.ai/mcp/servers/loonshoot/agent_vault)
- Passkey-backed human approval for high-risk MCP actions pattern post. — [dev.to](https://dev.to/goodroom/adding-passkey-backed-human-approval-to-high-risk-mcp-actions-38h)
- Enterprise pattern: CIBA async authorization pushes approval to a separate trusted device (Auth0, Twilio); guidance is to name the specific action in the notification. — [Auth0](https://auth0.com/ai/docs/intro/asynchronous-authorization), [Twilio](https://www.twilio.com/docs/agent-identity/concepts/ciba), [Auth0 blog](https://auth0.com/blog/building-secure-ai-agents-microsoft-agent-framework-auth0-part-4-human-in-the-loop-approval)
- WorkOS describes step-up authentication to pause sensitive agent tool calls. — [WorkOS](https://workos.com/blog/step-up-authentication-ai-agents)

### Inferences
- A Home Assistant actionable-notification standby unlock appears to be novel relative to these tools; secretd would likely build that piece itself, optionally reusing the CIBA-style "challenge-bound, action-named, short-window" guidance.
- Local Touch ID/dialog prompts run in the same user session the agent may share; phone approval is a stronger separation, which is the stated reason for secretd's design.

### Gaps
- No project found using Home Assistant, ntfy, Pushover or APNs for agent secret approval (search coverage limited).
- Touch ID claims are README/blog level only.

## 4. Agent identity and short-lived credential issuance (Arcade, Composio, Keycard, Aembit, Astrix, Natoma, etc.)

### Takeaway
This is mostly enterprise SaaS aimed at fleets of cloud agents, not a single dev workstation. Only Keycard has a coding-agent product (early access); Anthropic ships Workload Authorization Grant for Claude Tag/Managed Agents, not local Claude Code. A March 2026 IETF individual draft (CB4A) is the closest published design to secretd but has no implementation.

### Cited Findings
- **Keycard** — emerged from stealth Oct 2025 with $38M; acquired Anchor.dev (Feb 2026); "Keycard for Coding Agents" released 2026-03-19, supports Claude Code/Cursor/Codex via `keycard run -- claude`; short-lived task-scoped credentials; early access, pricing not public; commercial. — [Help Net Security](https://www.helpnetsecurity.com/2025/10/22/keycard-ai-agents-identity-access-platform/), [Keycard](https://keycard.ai/keycard-for-code/), [docs](https://docs.keycard.ai/guides/secure-agentic-coding), [StreetInsider](https://www.streetinsider.com/Globe+Newswire/Keycard+Releases+Runtime+Governance+for+Autonomous+Coding+Agents/26191084.html)
- **Aembit** — independent; workload identity replacing static credentials; MCP Identity Gateway, "blended identity". Commercial. — [Hackread](https://hackread.com/astrix-aembit-alternatives-ai-agent-identity-security/)
- **Astrix** — reported acquired by Cisco (June 29, 2026, ~$400M); sources disagree on exact dates (one says new-license sales ended June 30). — [Hackread](https://hackread.com/astrix-aembit-alternatives-ai-agent-identity-security/)
- **Anthropic Workload Authorization Grant** — open standard on OAuth; per-agent short-lived credentials for your systems; public beta for Claude Tag, private beta for Managed Agents (changelog dated Dec 8, 2026). Not for local CLI agents. — [Claude changelog](https://claude.com/changelog/workload-authorization-grant-beta)
- **IETF draft CB4A** (draft-hartman-credential-broker-4-agents-00, 2026-03-29, single author at SANS, Informational, expires 2026-09-30, apparently individual submission): SPIFFE/SPIRE identity, policy decision point vs credential delivery point split, DPoP, tiers (auto / human-in-the-loop / FIDO2 MFA), hash-chained audit, canary credentials, fail-closed, network enforcement to prevent broker bypass. No reference implementation. Expired by today. — [IETF](https://www.ietf.org/archive/id/draft-hartman-credential-broker-4-agents-00.html)
- Arcade/Composio/Natoma: see section 2; all hosted commercial runtimes.

### Inferences
- None of these self-host cleanly on a laptop; they are alternatives only if the team accepts a SaaS in the credential path. CB4A's tiering (auto / human / MFA) is a useful vocabulary for secretd's agent-scoped vs standby sets.

### Gaps
- Did not verify Aembit/Natoma/Astrix product details beyond secondary sources; no Composio-specific agent-auth detail gathered.
- Keycard GitHub/CLI source not found (no matching public repo); open-source status unverified.

## 5. Mapping onto secretd features and adopt-vs-build

### Takeaway
No single project covers secretd's combination (peer-uid Unix socket to a separate `agent` user, TTL leases, raw values only for agent-scoped tokens, reviewed action scripts, phone-approved standby set, audit). Partial overlaps: s-gw/mcp-warden/Opaque for actions+approval+audit; Agent Vault/OneCLI for HTTP injection; Opaque for broker-identity separation.

### Cited Findings (feature matrix; "Y" = documented by vendor, "?" = not stated)
| Project | TTL/expiry | Peer/agent auth | Action not secret | Approval | Audit | macOS | Self-host |
|---|---|---|---|---|---|---|---|
| Agent Vault | session tokens (TTL undocumented) | agent token | HTTP injection only | none | request log, no bodies | Y | Y |
| OneCLI | session end date | session token | HTTP injection | needs-approval, 3 min, dashboard | session list; per-request ? | Y (Docker) | Y |
| AgentSecrets | ? | agent token | HTTP injection | interactive (vague) | hash-chained | Y | Y |
| mcp-warden | approval windows, grants | stdio only | presets (http/ssh/db) | dialog/Telegram | hash-chained | Y | Y (local) |
| s-gw | once/window/session | ? | handle+command | native app | Y | Y (primary) | Y (local) |
| Opaque | manifest expiry, action limit | dedicated broker identity recommended | task manifests | Touch ID | Y | Y | Y (local) |
| Kontext | short-lived tokens | OIDC | token exchange | none yet | per tool call | Y (brew) | ? hosted |
| Keycard / Aembit / Natoma / Arcade | Y | Y | Y | varies | Y | n/a | commercial/hosted |
Sources: READMEs and docs linked in sections 1-4.

### Inferences
- Adopt candidates for parts: OneCLI or Agent Vault for HTTP API token injection (replaces a custom proxy); s-gw or mcp-warden as reference/fork for the action model and audit chain. Build still needed for: peer-uid socket, TTL leases for raw agent-scoped tokens, Home Assistant standby approval, and egress enforcement for the `agent` user.
- Risk of adopting: all are months old with small communities, mostly single maintainers, with no independent audits; s-gw core is proprietary; Agent Vault license ambiguous.

### Gaps
- No hands-on testing; no Hacker News/Lobsters discussion found; no independent security review of any listed project.
