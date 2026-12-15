# Secret managers: AI-agent features (2025-2026), as of 2026-12-15

Scope note: vendor-sourced claims are marked "vendor-stated". No independent testing was done. Research stopped at about 23 tool calls; several product pages were only partly readable.

## 1Password: what does it offer for agents, and what does the agent see?

### Takeaway
1Password has the most mature agent story. Its Environments MCP server (Codex, Kiro, Cursor) lets the agent manage variable NAMES without seeing values. Secrets reach the app via a locally mounted .env FIFO with approval in the desktop app. The FIFO does not tell processes apart, so a co-resident agent can read it after approval. `op run` puts values in the child env.

### Cited Findings
- Environments MCP server launched natively in OpenAI Codex on 2026-05-20. It runs as a local MCP server. Codex can create Environments, list and manage variable names, and prepare project config. Secret values are not returned to the agent. Available to Business or Personal accounts. — [1Password blog](https://1password.com/blog/1password-trusted-access-layer-for-openai-codex)
- Extended to Kiro (June 2026) and the Cursor Marketplace (July 2026). — [search summary of 1Password pages](https://1password.com/blog/the-1password-environments-mcp-server-is-now-on-cursor-marketplace), [Kiro](https://1password.com/blog/1password-kiro-trusted-access). Dates come from the search summary, not a full page read. Unverified.
- Claude Code and Gemini CLI support for the Environments MCP server: not found. Only Codex, Kiro and Cursor were confirmed. A third-party page mentions "1Password for Claude in Chrome" (July 2026), which is a browser extension. — [flaviocopes.com](https://flaviocopes.com/ai-agent-passwords.md), unverified. See also [1Password for Claude](https://1password.com/blog/1password-for-claude), not read.
- Local .env mount: secrets are mounted at a chosen path as a UNIX named pipe (FIFO) and never written to disk. 1Password asks you to authorize the first read. Approval lasts until 1Password locks, so later reads do not prompt. "There's no distinction made between different processes reading the file." Mac and Linux only. Needs the desktop app. Up to 25 mounted files per device. Not built for concurrent readers (the first reader wins, others may hang). Offline gives the last synced contents. — [1Password docs](https://www.1password.dev/environments/local-env-file/)
- 1Password's stated policy: it will not use MCP to hand raw credentials to agents. Its reasons: no strong revocation once a secret is in context, and agents may cache or share it. — [1Password blog](https://blog.1password.com/where-mcp-fits-and-where-it-doesnt), seen via search summary only.
- `op run` resolves `op://` references and passes the values to the launched process at runtime. — [1Password blog, 2026-10-27](https://1password.com/blog/reducing-credential-exposure-ai-agents). So the child has the secret in its env. Third-party skill audits flag `op run --no-masking -- printenv ...` as a leak path in agent workflows and recommend banning `--no-masking`. — [ClawHub audit](https://clawhub.ai/aperdigaokbk/skills/1password/security-audit), low-quality source. I did not read the `op run` masking docs, so the default masking behaviour is unverified.
- The same blog proposes a "Credential Broker" that injects credentials at runtime. For browser agents, the extension fills the login and the agent never sees the credential. A human approves on their device. — [same blog](https://1password.com/blog/reducing-credential-exposure-ai-agents). Availability of the Credential Broker was not verified.
- Agentic Autofill with Browserbase: early access from 2025-10-08. Humans approve credential requests by default. This is browser login only, not a CLI or env path. — [1Password press](https://1password.com/press/2025/oct/browserbase-ai-security-partnership), [Browserbase](https://browserbase.com/blog/1password-agentic-autofill)
- CLI weakness (HN, Oct 2025): once a user approves an app, a malicious extension in that app can use `op` without a fresh prompt. The report was filed in Oct 2023 and was still default on macOS at disclosure. 1Password says defending against local malware is not feasible. Commenters note service accounts never prompt and the token sits in an env var. — [HN thread](https://news.ycombinator.com/item?id=45478553)
- 1Password's CTO says prompt injection remains a real risk, since an injected instruction could make the agent request access the user did not intend. — [The New Stack](https://thenewstack.io/?p=22830587), via search summary only.

### Inferences
- The FIFO mount is closest to our `secret run`, but it has weaker isolation. Approval is per unlock session, not per decrypt, and any same-user process (including the agent) can read it after one approval. Touch ID per decrypt in our design is stricter.
- A separate `agent` macOS user would be a boundary 1Password does not provide. The desktop-app approval and the FIFO are per-user.
- The MCP "names only" pattern is useful: the agent edits config without values.

### Gaps
- Whether the 1Password CLI offers per-process Touch ID, and the biometric session duration, were not verified.
- Whether `op run` masks output by default, and whether Credential Broker is shipping, were not verified.
- Pricing: only "Business or Personal" eligibility was confirmed. Plan prices were not looked up.
- Audit log coverage for Environments reads was not found.

## Bitwarden

### Takeaway
Bitwarden's agent features are early. The MCP server is a proof of concept, and the Agent Access SDK is alpha. Its `bws run` was not researched here, so there is no verified agent-specific feature set for Secrets Manager.

### Cited Findings
- MCP server launched July 2025. It is local and wraps the Bitwarden CLI. Bitwarden's community forum calls it a proof of concept, not for production. It recommends a local self-hosted LLM. — [Help Net Security](https://www.helpnetsecurity.com/2025/07/11/bitwarden-mcp-server/), [community forum](https://community.bitwarden.com/t/bitwarden-mcp-server/86665), [Bitwarden blog](https://bitwarden.com/blog/bitwarden-mcp-server/)
- The MCP server can retrieve passwords and TOTP codes, so the agent DOES see secret values through it. — [Bitwarden blog 2026-05-05](https://bitwarden.com/blog/how-bitwarden-helps-secure-agentic-ai-access-to-your-credentials/)
- Agent Access SDK (alpha, free on GitHub): just-in-time access, human-in-the-loop approvals, end-to-end encrypted. Credentials are "injected into their workflow execution." Not for production. How approval works, who approves and for how long was not documented. — [same post](https://bitwarden.com/blog/how-bitwarden-helps-secure-agentic-ai-access-to-your-credentials/)
- Secrets Manager: open source, end-to-end encrypted, machine-based access controls, audit of access operations, 14-day business trial. — [same post](https://bitwarden.com/blog/how-bitwarden-helps-secure-agentic-ai-access-to-your-credentials/)

### Inferences
- Bitwarden does not match our requirements yet. The one feature that does (Agent Access SDK) is alpha.

### Gaps
- `bws run` behaviour, Secrets Manager pricing for individuals, and the Bitwarden SSH agent were not covered. SDK/MCP repo stars and release dates were not checked.

## Infisical

### Takeaway
Infisical's Agent Vault is the closest commercial analogue to a "secret never reaches the agent" design. It is a MITM proxy that swaps placeholder values for real credentials on the wire. It is in preview, and no human-approval-per-access flow was documented.

### Cited Findings
- Agent Vault (Infisical): agents connect to APIs, MCP servers, databases and SSH through a proxy that attaches real credentials, so the agent never handles them. — [Infisical docs](https://infisical.com/docs/documentation/platform/agent-vault/overview)
- Sessions are time-bound grants with a chosen expiry (e.g. `--ttl 1h`). Revoking or expiring stops credential attachment within about a minute. Per-service limits on hosts, methods and paths. The article calls the product "in preview" (published 2026-10-27). — [Infisical blog](https://infisical.com/blog/dont-give-ai-agents-your-env)
- No human approval workflow is described. A "Hooks" feature lets your own server allow or refuse requests before credentials are attached. Session logs record each request, kept by Infisical or in your S3 bucket. — [Infisical docs](https://infisical.com/docs/documentation/platform/agent-vault/overview)
- The earlier open-source `Infisical/agent-vault` repo says it is no longer recommended for new setups and points to the Infisical product. MIT licence except the `ee` directory. Its installer supports macOS and Linux. Default storage is SQLite. — [README](https://raw.githubusercontent.com/Infisical/agent-vault/main/README.md)
- Infisical's agents page says approval policies in Infisical PAM also apply to agent requests (human approval or auto-approve). — via search summary of [infisical.com/ai-agents](https://infisical.com/ai-agents.md), page not read.
- Other products: Agent Sentinel (an MCP gateway with per-endpoint tool selection and PII filtering), a secrets MCP server (`npx -y @infisical/mcp`), and AI Skills. — [Agent Sentinel docs](https://infisical.com/docs/documentation/platform/agent-sentinel/overview), search summary only. Reported $40M raise: [BankInfoSecurity](https://www.bankinfosecurity.com/infisical-raises-40m-to-secure-ai-agent-credentials-a-33297), headline only.

### Inferences
- The proxy approach protects HTTP credentials only. It does not help for secrets a local binary needs in its env, such as DB URLs for `rails`.
- It overlaps with the lease-broker plan. Real-money-style approvals (phone) are not offered as far as found.

### Gaps
- Pricing, self-hosting of the new Agent Vault, and the hosted/cloud boundary were not stated in the pages read.

## HashiCorp Vault / HCP Vault

### Takeaway
Vault has shipped real agent-identity features, but only in Vault Enterprise 2.1. They suit organisations with an IdP, and they are overkill for one workstation. The Vault MCP server is experimental and can expose secrets to the model.

### Cited Findings
- "Agentic IAM" announced 2026-05-12 (early access), public preview 2026-06-23, GA in Vault Enterprise 2.1 per a post dated 2026-09-01. It adds an Agent Registry, per-request signed OAuth JWTs with ephemeral Vault tokens that last only for the request, required RFC 9396 `authorization_details`, delegated on-behalf-of via RFC 8693 token exchange, and audit logging that records both user and agent. — [HashiCorp GA post](https://hashicorp.com/en/blog/hashicorp-vault-agentic-iam-is-now-generally-available), [announcement](https://hashicorp.com/en/blog/announcing-native-ai-agent-support-in-hashicorp-vault) (dates from search summary)
- The GA post does not mention human approval, and does not say if the features are in Community Edition. — same GA post
- Vault MCP server: tools for KV mounts and secrets (list, read, write, delete), some PKI. Docs warn not to use it with untrusted MCP clients or LLMs, because it may expose secrets. HashiCorp calls its MCP servers experimental. — [Vault MCP docs](https://developer.hashicorp.com/vault/docs/ai/mcp-server), [HashiCorp blog](https://www.hashicorp.com/en/blog/build-secure-ai-driven-workflows-with-new-terraform-and-vault-mcp-servers) (via search summary)
- Validated pattern for dynamic secrets for AI agents (Vault Enterprise or HCP Vault Dedicated). — [HashiCorp validated pattern](https://developer.hashicorp.com/validated-patterns/vault/ai-agent-identity-with-hashicorp-vault)

### Inferences
- Dynamic secrets (DB, cloud) with short TTLs remain the strongest "lease" primitive and match our broker's model. Running Vault just for that is heavy for an individual.

### Gaps
- Open-source/Community feature split, HCP pricing, and macOS/offline use were not verified. OpenBao (the open-source fork) was not researched.

## Doppler

### Takeaway
Doppler markets scoped, expiring, read-only credentials per coding agent, injected at runtime as env vars. It is a SaaS with no per-access human approval found.

### Cited Findings
- "Give every coding agent its own scoped, read-only, expiring set of credentials. Injected at runtime, kept out of your project files, never editable by the agent itself." Labelled a Team plan feature. — [Doppler agents page](https://www.doppler.com/agents)
- Claude Code page: secrets are injected as env vars into the process, never touch a .env, and are gone when the process exits. — [Doppler Claude Code page](https://www.doppler.com/agents-claude-code) (via search summary). That is the same child-env weakness as `op run`.
- MCP server has a read-only mode. Without it the server can create and update secrets and read activity logs. — [Doppler MCP docs](https://docs.doppler.com/docs/mcp)
- A Sept 2026 product showcase claims raw secrets stay out of model context. — [Help Net Security](https://helpnetsecurity.com/2026/09/08/product-showcase-doppler-secrets-management-platform), vendor showcase.

### Gaps
- Pricing figures, offline behaviour, and whether the Doppler MCP server returns secret values to the model were not verified.

## Akeyless, Keeper, Delinea

### Takeaway
Enterprise PAM vendors offer brokered access where the agent never receives the credential. Keeper is the only one found with per-request biometric approval on a developer desktop. All are vendor-stated.

### Cited Findings
- Keeper Developer Center (announced 2026-12-10): in the Keeper Vault desktop app, at no extra cost. Keeper MCP runs locally with per-capability toggles (read-only, data-modifying, high-risk). Agents can request JIT access to KeeperPAM resources without receiving credentials. The user gets a real-time biometric or password prompt before a query runs. Property Files (.env, JSON, YAML) are mounted virtually, not on disk, with an approve/deny prompt when a process requests the file. The agent can see record titles and types but not secret fields. — [Unite.ai](https://www.unite.ai/keeper-security-puts-ai-agent-controls-in-new-developer-center/), [MSSP Alert](https://www.msspalert.com/news/keeper-adds-secure-ai-agent-integration-to-secrets-manager). Five days old at research time, so there is no field track record.
- Akeyless: SecretlessAI (July 2025) and "Agentic Runtime Authority." Credentials are issued just in time for approved actions and not exposed to Claude. For Codex, the MCP server pulls secrets and injects them into the child process env at execution time. — [Akeyless Codex post](https://www.akeyless.io/blog/akeyless-secretless-access-openai-codex/), [Help Net Security](https://www.helpnetsecurity.com/2025/07/17/akeyless-secretlessai/). Note the child env again.
- Delinea has an MCP bridge to Secret Server with AI-driven approvals for secret requests. — [Delinea blog](https://delinea.com/blog/keep-api-keys-out-of-chat), headline only.

### Gaps
- Teller: no results found. Akeyless and Keeper pricing for individuals not found.

## AWS and GitHub

### Takeaway
AWS has the standard short-lived credentials pattern. GitHub's Copilot cloud agent passes secrets as env vars with log masking only. Neither offers a local human-approved lease.

### Cited Findings
- AWS guidance for coding agents: sign in with IAM Identity Center (`aws sso login`) to get credentials that expire after hours. Use a narrow role. Block long-term keys with SCPs. — [AWS Builder Center](https://builder.aws.com/content/3LsOMzyxMRNRvayNkHUICkilzdu/protect-ai-coding-agents-from-credential-theft-on-amazon-bedrock), [AWS ML blog](https://aws.amazon.com/blogs/machine-learning/claude-code-deployment-patterns-and-best-practices-with-amazon-bedrock)
- AWS MCP Server supports OAuth with IAM federation and Identity Center. — [AWS Security Blog](https://aws.amazon.com/blogs/security/secure-ai-agent-access-patterns-to-aws-resources-using-model-context-protocol/)
- AWS IAM previews SPIFFE identities for agents and workloads. The summary gave the date 2026-12-04. Unverified. — [Unite.ai](https://www.unite.ai/aws-iam-previews-spiffe-identities-for-ai-agents-and-workloads/)
- GitHub Copilot cloud agent: "Agents secrets and variables" added 2026-05-08, configurable at org level. The agent cannot see Actions, Codespaces or Dependabot secrets. Values are env vars (except `COPILOT_MCP_`-prefixed ones, visible only to MCP servers). Values are masked in session logs. — [GitHub changelog](https://github.blog/changelog/2026-05-08-more-flexible-secrets-and-variables-for-copilot-cloud-agent), [docs](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/configure-secrets-and-variables)
- Copilot CLI accepts fine-grained PATs with the "Copilot Requests" permission via `COPILOT_GITHUB_TOKEN`. — [Copilot CLI reference](https://docs.github.com/en/enterprise-cloud@latest/copilot/reference/copilot-cli-reference/cli-command-reference)

### Gaps
- GitHub App token lifetime changes (Oct 2026 "stateless installation tokens") were not read. IAM Roles Anywhere and Secrets Manager agent features were not found. The claimed July 2026 "Copilot CLI no longer needs a PAT in Actions" is unconfirmed.

## Which support per-access human approval, time-limited grants, audit, and injection without the agent holding the value?

### Takeaway
No product found matches the combination of per-decrypt Touch ID, TTL leases with phone approval for extra grants, and a separate-user boundary. The closest are 1Password (approval, FIFO), Keeper (approval, JIT, virtual mounts) and Infisical Agent Vault (TTL sessions, no value in the agent).

### Cited Findings
- Human approval per access: 1Password (per unlock session for FIFO; per request for Agentic Autofill), Keeper (biometric or password per request), Delinea and Infisical PAM policies (vendor-stated). Not documented for Doppler, Vault agentic IAM, Bitwarden SDK (alpha, details missing). Sources as above.
- Time-limited grants: Infisical Agent Vault sessions with TTL, Doppler expiring credentials, Vault ephemeral per-request tokens and dynamic secrets, AWS SSO sessions. Sources as above.
- Injection without the agent holding the value: Infisical (proxy, HTTP only), Keeper (virtual mount, DB tunnel), 1Password MCP (names only). Env-var injection (`op run`, Doppler, Akeyless Codex) leaves the value in the child env.
- Audit: Vault (user plus agent recorded), Infisical session logs. 1Password, Keeper and Doppler audit detail was not found.

### Inferences
- Env-var injection is the common weak point: any agent that can run `env` or `printenv` in the child's shell sees the value. Our `secret run` shares this weakness unless the child is not the agent's shell.
- Commercial products mostly protect one boundary (the agent's context). They do not address the case where the agent is the same OS user as the unlocked vault. Our separate `agent` user and per-decrypt Touch ID is a stronger local boundary than any found.

### Gaps
- No tool was tested hands-on. All "never sees the value" claims are vendor-stated.

## Cost, self-hosting, macOS, offline

### Takeaway
Only partial data. Open-source or self-hostable: Infisical (MIT core with `ee` dir), Bitwarden Secrets Manager (open source), Vault (Enterprise for agent features). 1Password is closed SaaS with a local desktop app.

### Cited Findings
- Keeper developer tools: no added cost. — [Unite.ai](https://www.unite.ai/keeper-security-puts-ai-agent-controls-in-new-developer-center/)
- Doppler agent credentials: Team plan. — [Doppler](https://www.doppler.com/agents)
- 1Password Environments MCP: Business or Personal accounts. FIFO mount: Mac and Linux only; offline uses last synced contents. — sources above.
- Infisical Agent Vault installer: macOS and Linux. — [README](https://raw.githubusercontent.com/Infisical/agent-vault/main/README.md)
- Bitwarden Agent Access SDK: free, alpha. — [Bitwarden blog](https://bitwarden.com/blog/how-bitwarden-helps-secure-agentic-ai-access-to-your-credentials/)

### Gaps
- Actual price lists, GitHub stars and last-release dates for CLIs and MCP servers were not collected (time budget). Teller was not found.
