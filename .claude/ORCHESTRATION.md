# Claude Code Orchestration

User-level multi-agent setup. Claude Code 2.1.319. Permission mode: `auto`.

## How to start

| Need | Command |
| --- | --- |
| A session dedicated to orchestration | `claude` (after global install the orchestrator is the default agent; `claude --agent orchestrator` also works) |
| Orchestrate one task in a session started with another agent or without the `agent` setting | `/orchestrate <task>` |
| Learn a subject in a live dialogue | `claude --agent teacher` |
| Onboard a repository | `/init-project-orchestration [path]` |

The protocol lives only in `agents/orchestrator.md`. Do not copy it into `CLAUDE.md`, which loads into every subagent (except agents with `omitClaudeMd`).

## How routing works

1. Detect the project's `CLAUDE.md`, agents, skills and stack.
2. Classify type, complexity (C1-C3) and risk (R1-R3).
3. Route using the table in `agents/orchestrator.md`.
4. Research with read-only agents.
5. Present a plan and wait for approval. C1 and R1 work uses the fast path and skips this, as do read-only reports.
6. Execute. C2/C3 changes are split into atomic tasks in a dependency DAG and run in waves. Run tasks in parallel only when file ownership does not overlap, with at most 3 write-capable agent calls per wave (hard max 4).
7. Verify with `test-runner`, `code-reviewer`, and `security-auditor` for R3.
8. Report in Vietnamese.

Escalation is haiku, then sonnet, then opus, up to 3 attempts per atomic task, retrying only the failing ones. A hook or classifier block stops that line of work.

## Roster

| Agent | Model | Access |
| --- | --- | --- |
| orchestrator | opus | Agent, read-only tools; main thread only |
| explorer | haiku | read-only |
| researcher | sonnet | read-only + web |
| skill-scout | sonnet | read-only + web; recommends skills, never installs |
| teacher | sonnet | read + web; Write only under ~/learning/ |
| architect | opus | read-only |
| implementer | sonnet | edit + Bash |
| quick-fixer | haiku | edit, no Bash |
| api-designer | sonnet | edit, no Bash |
| ui-ux-engineer | sonnet | edit + Bash |
| test-writer | sonnet | edit + Bash, test files only |
| test-runner | haiku | read + Bash, no edit tools |
| debugger | opus | edit + Bash |
| performance-optimizer | sonnet | edit + Bash |
| code-reviewer | sonnet | read + read-only Bash hook |
| security-auditor | opus | read + read-only Bash hook |
| data-engineer | sonnet | edit + Bash, non-production only |
| devops-engineer | sonnet | edit + Bash, no deploy |
| aws-engineer | sonnet | read + Bash (aws allowlist), no AWS mutation |
| web-scraper | sonnet | Write of new files under `$HOME/scrape-out/` only, fetch and playwright-web MCP; no Read, Grep, Glob or Bash |
| chrome-operator | sonnet | Claude in Chrome MCP tools only (14 `mcp__claude-in-chrome__*`); no Bash, Read, Write or Edit |
| doc-writer | haiku | edit, no Bash |
| release-manager | sonnet | edit + Bash, no tag, publish or deploy; may commit, push, open a PR and merge only through `git-publish.sh` at the registered level |

## Skills registry

Agents with an explicit `tools` list have no Skill tool, so `skills:` preloads the whole `SKILL.md` on each spawn. Keep preloaded skills near 120 lines or less, with detail in `references/`.

| Skill | Source | Used by | Last reviewed |
| --- | --- | --- | --- |
| testing-strategy | custom 1.0.0 | test-writer | 2026-11-08 |
| performance-profiling | custom 1.0.0 | performance-optimizer, debugger | 2026-11-08 |
| security-review-owasp | custom 1.0.0 | security-auditor | 2026-11-08 |
| db-migrations-safe | custom 1.0.0 | data-engineer | 2026-11-08 |
| api-design | custom 1.0.0 | api-designer | 2026-11-08 |
| docs-writing | custom 1.0.0 | doc-writer | 2026-11-08 |
| git-workflow | custom 1.0.0 | release-manager | 2026-11-09 |
| ui-implementation | custom 1.0.0 | ui-ux-engineer | 2026-11-09 |
| teaching-method | custom 1.0.0 | teacher | 2026-11-09 |
| ci-cd-pipelines | custom 1.0.0 | devops-engineer | 2026-11-08 |
| multi-stage-dockerfile | github/awesome-copilot@caab1f6 | devops-engineer | 2026-11-08 |
| java-junit | github/awesome-copilot@52a5840 | test-writer, through `testing-strategy` | 2026-11-08 |
| swift-testing-pro | twostraws/swift-testing-agent-skill@2d6bba1 | test-writer, through `testing-strategy` | 2026-11-08 |
| orchestrate | custom 1.0.0 | main session | 2026-11-08 |
| init-project-orchestration | custom 1.0.0 | main session | 2026-11-09 |
| apple-design | github.com/dickwu/apple-design-skill@904b0ee | ui-ux-engineer, by brief only | 2026-11-08 |
| find-skills | vercel-labs/skills@d3701c1 (MIT, vendored; does not auto-update) | skill-scout | 2026-11-09 |
| gsap-web | custom 1.0.0 | ui-ux-engineer, read on demand by path | 2026-11-09 |
| threejs-web | custom 1.0.0 | ui-ux-engineer, read on demand by path | 2026-11-09 |
| css-motion | custom 1.0.0 | ui-ux-engineer, read on demand by path | 2026-11-09 |
| gsap-threejs | custom 1.0.0 | ui-ux-engineer, read on demand by path, with the two above | 2026-11-09 |
| browser-verification | custom 1.0.0; needs the optional `playwright-cli` (`brew install playwright-cli`, then `brew pin playwright-cli`), installed by the user, not by `install.sh` | ui-ux-engineer, read on demand by path when `playwright-cli` exists | 2026-11-09 |
| figma-workflow | custom 1.0.0; needs the optional `figma` MCP server, registered by the user | ui-ux-engineer (build and draft), code-reviewer (read-only compare), read on demand by path | 2026-11-15 |
| aws-safe-ops | custom 1.0.0; needs an AWS IAM Identity Center profile `claude-agent`, set up by the user | aws-engineer | 2026-11-18 |
| web-scrape-safe | custom 1.0.0; needs the optional `fetch` and `playwright-web` MCP servers (and `firecrawl` only when used), registered by the user | web-scraper | 2026-11-19 |
| gsap-core, gsap-timeline, gsap-scrolltrigger, gsap-plugins, gsap-performance, gsap-react | greensock/gsap-skills@aed9cfd (MIT, vendored; does not auto-update) | ui-ux-engineer, through `gsap-web` | 2026-11-09 |
| threejs-fundamentals, threejs-performance, threejs-loaders, threejs-react-three-fiber, threejs-shaders, threejs-postprocessing, threejs-materials, threejs-textures, threejs-lighting, threejs-animation, threejs-interaction, threejs-geometry | CloudAI-X/threejs-skills@0e18186 (MIT, vendored; does not auto-update) | ui-ux-engineer, through `threejs-web` | 2026-11-09 |

Skill vetting, 2026-11-08:

| Candidate | Result | Reason |
| --- | --- | --- |
| github/awesome-copilot@multi-stage-dockerfile | Passed, selected | One 46-line file, no scripts or network use, MIT |
| wshobson/agents@github-actions-templates | Rejected | 322 lines; static cloud keys and tag-pinned actions conflict with devops rules |
| josiahsiegel/claude-plugin-marketplace@docker-best-practices | Rejected | 659 lines, too large to preload |
| callstackincubator/agent-skills@github-actions | Rejected | Specific to mobile build artifacts |
| github/awesome-copilot@java-junit | Passed, selected | No scripts or network use; full text reviewed |
| twostraws/swift-testing-agent-skill@swift-testing-pro | Passed, selected | No scripts or network use; full text reviewed |
| anthropics/knowledge-work-plugins@testing-strategy | Not selected | Test plans only; name clashes with the custom skill |
| affaan-m/ecc@springboot-tdd | Rejected | Uses deprecated `@MockBean`; enforces coverage and JaCoCo |
| shipshitdev/skills@nestjs-testing-expert | Rejected | 39 stars, no license |
| github/awesome-copilot@pytest-coverage | Rejected | Pushes for 100% line coverage |
| manutej/luxor-claude-marketplace@jest-react-testing | Rejected | 1303 lines, 63 stars |
| obra/superpowers and addyosmani/agent-skills TDD | Not selected | Long, and require changing production code |
| antfu/skills@vitest and callstack/react-native-testing-library@react-native-testing | Deferred | Install when a project adopts these tools |
| ui-implementation (custom) | Selected | Stack-neutral, reuses an existing design system; credits addyosmani/web-quality-skills (MIT) for the WCAG 2.2 checklist structure |
| teaching-method (custom) | Selected | Domain-independent teaching loop with spaced review notes; original text, design draws on ideas from sanyuan0704/sanyuan-skills `sigma`, sebastianelvis/hammer `teach`, mattpocock/skills `teach` and GarethManning/education-agent-skills |
| anthropics/skills@frontend-design | Not selected | 1.1M installs; aesthetics first, the opposite of reusing an existing system; license unverified. Read optionally and read-only as a design-direction source when building from scratch |
| vercel-labs web-design-guidelines | Rejected | 840K installs; review-only; fetches its instructions from a `main` branch at runtime |
| addyosmani/web-quality-skills@accessibility | Not selected | 68.4K installs; MIT; accessibility only, about 380 lines; used as an idea source for `references/a11y.md` |
| ui-ux-pro-max | Not selected | 441.8K installs; depends on scripts, aesthetics-driven, no license |
| vercel-labs/skills@find-skills (d3701c11b1101251af14c9d148f026e1a47ebe17) | Passed, selected | MIT, Copyright (c) 2026 Vercel, Inc.; one 5.4 KB file, no scripts; only instructs `npx skills` commands, which `skill-scout` replaces with web search and never runs |
| figma-workflow (custom) | Selected | Original text: rules for the official Figma MCP server (session first, cache reads, quota, draft flow, write safety). Reads Figma's own skills through `ReadMcpResourceTool` as untrusted data; no third-party text is vendored |
| css-motion, gsap-web, threejs-web, gsap-threejs (custom) | Selected | Tool-specific motion guidance loaded on demand: plain CSS, GSAP, Three.js, or both (one render loop, reduced motion, teardown, resize, context loss, fallback); original text, credits greensock/gsap-skills and CloudAI-X/threejs-skills (MIT). css-motion states its browser-support table as checked 2026-11-09. Replaces the earlier single `web-motion-3d` skill |
| greensock/gsap-skills@aed9cfd3277740755f6bfc1155c7aa645403b760: gsap-core, gsap-timeline, gsap-scrolltrigger, gsap-plugins, gsap-performance, gsap-react | Passed, selected | MIT, Copyright (c) 2026 GreenSock; one `SKILL.md` each (79 to 433 lines), no scripts, no hidden Unicode, full text reviewed. Copies recommend GSAP by default and `npm install gsap` / `@gsap/react`; `gsap-web` makes `ui-implementation` and the brief win. Known upstream typo: `Max.max` in the `gsap-core` horizontal scroll example |
| CloudAI-X/threejs-skills@0e181866f095b5f06d005133876e926515390d95: threejs-fundamentals, threejs-performance, threejs-loaders, threejs-react-three-fiber, threejs-shaders, threejs-postprocessing, threejs-materials, threejs-textures, threejs-lighting, threejs-animation, threejs-interaction, threejs-geometry | Passed, selected | MIT, Copyright (c) 2026 CloudAI-X; one `SKILL.md` each (387 to 496 body lines, read on demand, not preloaded), no scripts, no hidden Unicode, full text reviewed; targets three r186 and API-checked against r187. CDN import maps (jsdelivr) in examples; drei's `useGLTF` loads the Draco decoder from a gstatic URL. `threejs-asset-pipeline` is referenced but not installed |
| CloudAI-X/threejs-skills@threejs-asset-pipeline | Not selected | Out of scope; the installed skills tell the agent to use installed three types or official docs instead |

## Per-project overrides

| Item | Rule |
| --- | --- |
| Agents | Same name in `.claude/agents/` overrides the user agent |
| Skills | The user skill wins on a name clash, so project skills need distinct names |
| `CLAUDE.md` | Project file sets stack commands and conventions, and cannot relax Safety |
| Permissions | Lists merge across scopes; a project cannot remove a user deny |
| `defaultMode: auto` | Only effective in user settings |
| Formatter hooks | Project opt-in only, after the formatter passes on a clean tree |

## Safety layers

- `hooks/guard-bash.sh`: blocks destructive, publishing and secret-reading shell commands, `claude mcp add|add-json|add-from-claude-desktop|remove|reset-project-choices`, and shell writes to `~/.claude.json` and any `.mcp.json`.
- `hooks/guard-write.sh`: protects secrets, this configuration, `~/.claude.json`, any `.mcp.json`, shell startup files (`.zshenv`, `.zshrc`, `.bashrc`, `.profile`, ...), `~/.jq`, `~/.config/fish/` and `~/Library/LaunchAgents/`. Changes here are applied manually by the user.
- `hooks/readonly-bash.sh`: allowlist for `code-reviewer` and `security-auditor`.
- `hooks/stop-verify-reminder.sh`: non-blocking test reminder for the orchestrator.
- `hooks/guard-mcp-serena.sh`: default-deny guard for Serena MCP tools (four symbol read tools only; path arguments checked). Changes here are applied manually by the user.
- `hooks/guard-mcp-playwright.sh`: default-deny guard for Playwright MCP tools (19 observe and interact tools; per-tool argument allowlist; file arguments denied, URL arguments limited to localhost, 127.0.0.1 and [::1]; every call denied when port 9 has a listener or `lsof` is missing). Works with the server's dead-proxy and `--allowed-origins` flags; see `README.md`. Changes here are applied manually by the user.
- `hooks/guard-mcp-context7.sh`: default-deny guard for Context7 MCP tools (`resolve-library-id` and `query-docs` only; strict argument shapes; paths and secret-like strings checked in query, library name and library id, code in query; deny reasons never echo the query). Only `researcher` has these tools. Changes here are applied manually by the user.
- `hooks/guard-mcp-figma.sh`: default-deny guard for the official Figma MCP server (11 allowlisted tools; per-tool argument allowlist, strict `fileKey`, `nodeId`, `sessionId` and `planKey` shapes, secret-like strings denied in free text; `use_figma` code capped with network and eval tripwires that are not a sandbox). Also guards `ReadMcpResourceTool`: server `figma` may read only Figma skill documents; other servers are denied from a subagent and pass through in the main session; a missing or non-string server is denied. `generate_image`, `generate_vector_illustration` and `weave_*` are denied. Only `ui-ux-engineer` (writes) and `code-reviewer` (3 read tools) have these tools. Changes here are applied manually by the user.
- `hooks/guard-aws.sh`: global default-deny grammar for the `aws` CLI. Allowed: `sts get-caller-identity`, `ec2 describe-*` (secret-bearing ones excluded), EC2 mutating verbs only with `--dry-run`, `s3 ls`, `s3api list-*`, `head-bucket`, a fixed set of `get-bucket-*` and `get-public-access-block`, `--version`, and `help` only as `aws help`, `aws <svc> help` or `aws <svc> <op> help` for `sts`, `ec2`, `s3` and `s3api` (allowlisted operations, not `s3 <op> help`); each call needs `--profile claude-agent` exactly once. Denied: `configure`, `sso`, login and logout, secret reads, `s3 cp|sync|mv|presign|rm|rb`, `s3api get-object`, `--debug`, `--endpoint-url`, `--cli-input-json|yaml`, `file://`, abbreviated flags, SDK inline scripts, aws behind wrappers and runners, and IaC deploy verbs. `AWS_*` is denied as an assignment or env prefix, through `export`/`declare`/`typeset`/`local`/`readonly`/`read`/`mapfile`/`printf -v`, and on any line that also runs aws, a wrapper or runner, a shell, `eval` or `source`; plain mentions pass. Global denies for every command: a pipe into a shell; a shell, `eval` or `source` with an expansion argument (a plain `"$VAR/path"` script without `-c` passes on lines without aws or `AWS_*`); a command word built from an expansion, substitution, escape, glob or brace (except `"$ENV_VAR/path"` and `"$(git rev-parse --show-toplevel)/path"` on such lines); aws together with `$(`, `${`, `$'`, backticks, braces, `eval` or arrays. Quoted heredoc bodies read by `cat`, `tee`, `git` or `git-publish.sh` are data. Known limit: `AWS_X=... <test command>` is denied. Deny messages start with `BLOCKED by guard-aws:`. Not a boundary: the profile has `PowerUserAccess` and no IAM read-only layer, and other scripts can use the cached SSO session. Changes here are applied manually by the user.
- `hooks/aws-agent-bash.sh`: strict per-agent Bash allowlist for `aws-engineer`, a fail-closed token grammar: outside single quotes only `[A-Za-z0-9_./:=,@%+-]`, spaces and the operators `|`, `&&`, `;`; only `aws jq grep head tail wc cut tr sort uniq echo date`, each with an option allowlist; no absolute, `~`, `..` or credential paths. aws segments are also checked by `guard-aws.sh`, which it runs from its own directory.
- `hooks/guard-mcp-web.sh`: global default-deny guard for the web-scraper's public-web MCP servers, on `fetch`, `playwright-web` and `firecrawl` (main session and subagents). Only `mcp__fetch__fetch`, 10 `mcp__playwright-web__browser_*` tools (navigate, navigate_back, snapshot, wait_for, click, press_key, network_requests, tabs, handle_dialog, close) and `mcp__firecrawl__firecrawl_scrape` and `firecrawl_map` pass; each tool has a per-argument allowlist with type checks (`browser_handle_dialog` only with `accept: false`). Every `url` must be at most 2048 characters and an `http(s)` DNS name: no IP literal, userinfo, port other than 80 or 443, local, internal, metadata or wildcard-DNS name (`nip.io`, `sslip.io`, `localtest.me`, `localho.st`, `vcap.me`, `local.gd`, `traefik.me`, `lacolhost.com`, ...; best-effort list), and no whitespace, control, non-ASCII, backslash or percent sign. Matcher `mcp__(.*([Ff][Ii][Rr][Ee][Cc][Rr][Aa][Ww][Ll]|[Pp][Ll][Aa][Yy][Ww][Rr][Ii][Gg][Hh][Tt]-[Ww][Ee][Bb]).*|[Ff][Ee][Tt][Cc][Hh]__.*)`: other servers' `fetch_*` tools are not routed. Servers must be registered as exactly `fetch`, `playwright-web` and `firecrawl`. Not a sandbox: a public name that resolves to a private address, `fetch` redirects and `playwright-web` redirects or in-page navigation are not caught; `/sandbox` with a domain allowlist is the real boundary. Changes here are applied manually by the user.
- `hooks/scrape-agent-write.sh`: per-agent `PreToolUse` hook on the `web-scraper` Write tool. Only Write passes, to an absolute path under `$HOME/scrape-out/` (lexical and physical; denied if `HOME` is unset or relative), extension `.json`, `.jsonl`, `.csv`, `.md` or `.py`, no `..`, `.` or empty segment, no control character (newline included), no hidden file name or directory below `$HOME/scrape-out`, `.py` only as `scrape_<slug>.py`, no `.claude`, `.git`, `.config`, `.ssh` or `.aws` segment, no symlink from `$HOME/scrape-out` down to the file, and no auto-loaded basename (any case): `conftest.py`, `sitecustomize.py`, `usercustomize.py`, `setup.py`, `__init__.py`, `__main__.py`, `noxfile.py`, `test_*.py`, `*_test.py`, `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `GEMINI.md`.
- `hooks/guard-mcp-chrome.sh`: global `PreToolUse` guard on `mcp__claude-in-chrome__.*`. A plain session without an agent (`claude --chrome`) is not affected. The orchestrator and every agent except `chrome-operator` are denied all Chrome tools. For `chrome-operator` it denies `browser_batch`, `file_upload`, `upload_image`, `switch_browser`, `list_connected_browsers`, `select_browser` and unknown tools or arguments. Every tool with a `tabId` needs a known tab (listed by the agent's latest `tabs_context_mcp` or created with `tabs_create_mcp`). Reads (`navigate` to lowercase http(s), at most 2048 characters, query at most 256, no userinfo; loopback hosts never host-locked, allowed until the run's first external navigate, the first non-loopback host becomes the run's only external host (key: exact host plus non-default port, so `example.com:8443` differs from `example.com`), host plus port at most 260 characters, path, query and fragment at most 512; `read_page`, `get_page_text`, `find`, `computer` screenshot, scroll, scroll_to, zoom, hover and wait, `resize_window`) pass on a known tab on any site; `navigate` drops that tab's confirmation. `tabs_close_mcp` passes on any known tab. Writes (clicks, typing, keys, drag, `form_input`, `javascript_tool`, `gif_creator`, console and network reads, `save_to_disk`) pass only on a known tab whose URL a `tabs_context_mcp` call confirmed as localhost, 127.0.0.1 or [::1] within 10 seconds, one write per confirmation, future timestamps denied. Mode split per run: once the run has navigated to an external host, all write-gated tools and loopback navigation are denied; once it has used a write-gated tool on loopback, navigation to an external host is denied (loopback reads before the first external visit are fine). Denials exit 2 with `BLOCKED by guard-mcp-chrome: ...`. It relies on `agent_type` in the hook input. No `permissions.deny` entries are added for Chrome. Changes here are applied manually by the user.
- `hooks/chrome-agent-state.sh`: per-agent `PostToolUse` hook on `chrome-operator` (never blocks). After `tabs_context_mcp`, `tabs_create_mcp`, `navigate` and `tabs_close_mcp` it records the known tabs and confirmations in `${TMPDIR:-/tmp}/claude-chrome-guard/<session_id>-<agent_id|main>.json` (directory mode 700, file mode 600) for the guard.
- `hooks/guard-mcp-playwright.sh` has two carve-outs: tools of `mcp__playwright-web__*` (exact prefix) are judged by `guard-mcp-web.sh`, and tools of `mcp__claude-in-chrome__*` by `guard-mcp-chrome.sh` (so plain `claude --chrome` sessions can use `browser_batch`); `mcp__playwright__*` is unchanged. `guard-write.sh` also denies writes under `~/.config/claude-scrape/` (login storage state), and `permissions.deny` blocks Read and Edit under `~/.config/claude-scrape/`, plus Read of `~/.zsh_history`, `~/.bash_history` and `~/.claude.json`. For the Chrome guard state directory `$TMPDIR/claude-chrome-guard/` there are no `permissions.deny` entries; `guard-write.sh` and `guard-bash.sh` protect it by best-effort name match (`claude-chrome-guard`, also in glob forms): they deny agent writes and commands touching it, and `guard-bash.sh` also blocks reading it (except a lone `grep` or `rg`), so inspect it from your own terminal. Processes running as the same user can still forge or delete the state.
- `hooks/filter-test-output.sh`: not a guard. It never blocks and fails open. It rewrites allowlisted test, build and lint commands so long output is trimmed and the full log is kept in `${TMPDIR:-/tmp}`. Disable with `CLAUDE_FILTER_OUTPUT=0`; see `README.md`.
- `permissions.deny`: blocks reads of env files, keys and credential directories.
- `hooks/git-publish.sh`: per-repository git level (off, `commit`, `push`, `pr`, `merge`) registered by the user with `enable` and kept in the user-level `~/.claude/git-publish.registry` (optionally with a GitHub account, `enable --account <login>`, shown by `status` as `account:`; see `README.md`). Only `release-manager` runs `status`, `plan`, `push`, `pr` and `merge` (no TTY), and only at a registered level and when the plan the user approved includes the step; merge needs CI with at least one SUCCESS check, none failing, none pending. When the approved plan includes merge, `release-manager` waits for CI (`ci --wait`) and merges at once on `passed` with no skipped checks on the SHA pushed in this conversation; otherwise (skipped checks, or a PR not pushed in this conversation) it needs one user confirmation (marking a hand-opened draft ready with `merge --mark-ready-only` needs only the approved plan). After CI nobody reviews the PR. "Only `release-manager`" is a rule, not enforced by the guard. CI results come from repo-authored workflows and scripts, so a commit editing a script CI runs can still fake green; only required status checks plus human review close that. `enable` and `disable` need a TTY and are for the user only. Direct `git push`, `gh pr create` and `gh pr merge` stay blocked. Conversation approval is not technically enforced, and this is not a security boundary: a deliberately evasive agent can still bypass the guards and grant itself a level, because regex cannot close this. Repositories at level `merge` therefore need branch protection with required status checks. Repo hooks (pre-push, husky, gitleaks) do not run on this route. `git commit` is not hook-gated, so the `commit` level is a rule agents follow by reading `status`.

The hooks fail closed when `jq` is missing or the input JSON is malformed. `guard-bash.sh` also blocks Bash writes to a project's `.claude/hooks/**`, `.claude/settings*.json`, `.claude/rules/**` and `.claude/agents/**` (top-level `agents/` and `skills/` are not affected), including `curl -o`, `wget -O/-P`, `tar -x -C`, `unzip -d`, `git checkout/restore` and `patch` aimed at them; reads stay allowed. `git-publish.sh` treats `.claude/**` (any depth), `CLAUDE.md`, `CLAUDE.local.md` and `.mcp.json` (any depth) like `.github/**` and CODEOWNERS: `merge` always refuses a change to them, and `push`, `pr` and `plan` need the `ci` opt-in (`enable ... --allow-ci-changes`, or `ci` in a cloud grant). Known gaps (accepted): `git apply`, `git checkout-index`, `patch -p0 < file`, interpreter writes. Files imported by `CLAUDE.md` via `@path` are not treated as policy files. A PR touching a policy file can never be merged through `git-publish.sh`, including routine re-export PRs; merge it by hand. The `init-project-orchestration` skill drafts project agents into `<repo>/.claude-draft/` for the user to move. Known false positives: writes to `.claude/settings.local.json`, a writer word in the same command segment as a protected path, and `cp x .claude/`.

To change this setup, edit the `claude-orchestration` repository and run `install.sh` yourself.

## Claude Code cloud

Cloud sessions load only the committed `.claude/` of the repository, not `~/.claude`. See `README.md` for the steps.

| Path | Purpose |
| --- | --- |
| `.claude/` | Generated export by `install.sh --project <repo> [--set-agent]`; do not edit by hand. This repository has none committed: generate it with `bash install.sh --project .` and commit it yourself (manual merge, because `.claude/**` is a policy path). Check with `bash tests/check-project-export.sh` |
| `project/` | Inputs for the export: `rules-preamble.md` and `settings.project.json` |
| `cloud/setup.sh` | Experimental environment setup script: installs a pinned commit of this setup into `/root/.claude` and rebuilds the git-publish registry from its `GRANTS` text |

- The export holds agents, skills, the hooks `guard-bash`, `guard-write`, `readonly-bash`, `stop-verify-reminder`, `filter-test-output`, `guard-mcp-serena`, `guard-mcp-playwright`, `guard-mcp-context7`, `guard-mcp-figma`, `guard-aws`, `aws-agent-bash`, `guard-mcp-web`, `scrape-agent-write`, `guard-mcp-chrome` and `chrome-agent-state` (run through `"$CLAUDE_PROJECT_DIR"`), `rules/orchestration.md` and `settings.json`. It never holds `git-publish.sh` or `apple-design`. Only the user runs it; the guards block agents from writing the hooks and settings.
- Publishing in cloud needs `cloud/setup.sh` (experimental, use with the export). With `CLAUDE_CODE_REMOTE=true`, `git-publish.sh` uses a REST backend (`gh api`) because the cloud GitHub proxy blocks GraphQL, and only `github:<owner>/<repo>` registry rows count; local path rows count only locally, so setting the variable cannot raise a level. `status` ends with `backend: local|cloud-rest`. `enable` and `disable` stay TTY-only and never write `github:` rows. Pull requests open ready at every level; for a draft opened by hand, `merge --mark-ready-only` refuses in cloud (use Ready for review on GitHub, then `ci --pr <n> --after-ready`). The merge sends the expected head SHA.
- In cloud the checks use the GitHub API, not the loopback remote: the base SHA from `git/ref/heads/<branch>` and, for `merge`, the PR changed files from `pulls/<n>/files` (refused on failure or at 3000 or more files). `pr` checks that the branch head on GitHub equals the pushed SHA, and the PR URL must be `https://github.com/<slug>/pull/<n>`. `push` goes to the verified URL, not the `origin` name, so `refs/remotes/origin/<branch>` is not updated. Slugs match case-insensitively and duplicate grants refuse. `cloud/setup.sh` empties the registry first on every run, so any failure leaves zero grants; if it cannot empty it, it removes it, and warns `REVOKE FAILED` only if that also fails. In cloud, `push` also needs an authenticated `gh` and `jq`; a repository whose default branch is not yet on GitHub (empty repository) is refused (fail closed). `push` also refuses if git URL rewriting (`insteadOf`, `pushInsteadOf`) would change the verified URL.
- Security model: publish levels and the guard hooks are a workflow guardrail, not a security boundary. A prompt-injected agent running as the same OS user (root in cloud) could bypass the regex guards (interpreter writes, `git apply`) and edit the registry or the hooks. The real boundary is GitHub: branch protection or rulesets with required status checks, and required reviews where possible. Grant `merge` in cloud only for protected or low-stakes repositories; prefer `pr`.
- Not verified: a REST merge through the cloud proxy; the repository config check under cloud-added git config entries; `HOME=/root`; whether `/root/.claude` hooks load in cloud. `~/learning` is ephemeral there.

## Changelog

### 1.21.0 - 2026-12-17

- Atomic task decomposition. The orchestrator splits C2/C3 changes into atomic tasks (one deliverable, one owner, disjoint owned files per wave, one runnable check, about 5 files or fewer) in a dependency DAG with typed dependencies (`Tk:contract`, `Tk:data`, `Tk:file`) and waves. Tasks are batched into dispatch units (one Agent call each, at most 4 tasks or about 8 files). Per wave: at most 3 write-capable dispatch units by default (hard max 4) and 6 read-only. The orchestrator builds the DAG for C2; `architect` builds it for C3, R3 or more than 8 tasks. A contract-first task is added when parallel tasks share an interface.
- The plan table is now `| # | Việc (nguyên tử) | Agent (model) | Phụ thuộc | Đợt | File sở hữu | Kiểm tra |`, with `Đợt chạy` and `Lượt gọi dự kiến` lines. Cost labels count dispatch units. Re-plan on BLOCKED or PARTIAL. Escalation applies per atomic task. The soft budget pause (calls after approval above max(12, N+4), or opus calls above max(3, planned opus)) is checked per task.
- `architect` step 4 emits atomic tasks with the same fields and a `WAVES` line.
- `tests/lint.py` errors when any agent other than `orchestrator` lists `Agent` or `Task` in `tools` (subagents must not spawn subagents).
- After merging, run `bash install.sh`.

### 1.20.0 - 2026-12-17

- New agent `chrome-operator` (sonnet) that drives the user's real Chrome through the Claude in Chrome extension. Modes: INSPECT (read any http(s) page, logged-in pages with `LOGIN-READ: yes`), LOCAL-DEBUG (interact with localhost apps, read console and network) and RECORD (GIFs of localhost flows). It has only the 14 `mcp__claude-in-chrome__*` tools and no Bash, Read, Write or Edit. Brief keys: `MODE`, `TARGET`, `LOGIN-READ`, `GOAL`, `MAX-PAGES`, `OUTPUT`.
- New hooks `hooks/guard-mcp-chrome.sh` (global guard: only `chrome-operator` may use Chrome tools; writes only on a known loopback tab confirmed by `tabs_context_mcp` within 10 seconds, one write per confirmation; host lock: loopback hosts are free, the first external host navigated to is the run's only external host, keyed by exact host plus non-default port, host plus port at most 260 characters, path, query and fragment at most 512, so one run covers one external site; mode split per run: after an external visit writes and loopback navigation are denied, after a write on loopback external navigation is denied, so a run is either external read or local interact) and `hooks/chrome-agent-state.sh` (per-agent state in `${TMPDIR:-/tmp}/claude-chrome-guard/`). Both are exported with `install.sh --project`. No `permissions.deny` entries for Chrome.
- `guard-mcp-playwright.sh` now skips `mcp__claude-in-chrome__*` (judged by `guard-mcp-chrome.sh`), so plain `claude --chrome` sessions can use `browser_batch`. `guard-write.sh` and `guard-bash.sh` deny agent writes and commands touching `$TMPDIR/claude-chrome-guard/` (best-effort name match on `claude-chrome-guard`; `guard-bash.sh` also blocks reading it, except a lone `grep` or `rg`). `javascript_tool` stays localhost-only; a localhost script can still send credentialed requests to sites you are logged into (CSRF), so use it on trusted local apps only.
- The orchestrator routes real-browser tasks (one `chrome-operator` at a time, one mode kind per run: external INSPECT or local LOCAL-DEBUG/RECORD, never mixed in one brief; INSPECT needs no plan approval, LOCAL-DEBUG and RECORD do) and never calls Chrome tools itself.
- After merging, run `bash install.sh`, then set up the extension as described in `README.md`.

### 1.19.0 - 2026-11-25

- `git-publish.sh pr` now opens pull requests ready for review (not draft) at every level, on the local and the cloud backend. Before, local `pr` opened a draft, and cloud opened a draft except at level `merge`.
- Unchanged: `merge` still refuses a draft, and `merge --mark-ready-only` (local) and `ci --after-ready` stay for a draft opened by hand. In cloud such a draft still needs a click on Ready for review on GitHub, and the `READY-CLICKED` brief line still applies.
- Docs updated: `README.md`, `agents/release-manager.md`, `agents/orchestrator.md`, `skills/git-workflow/SKILL.md`. After merging, run `bash install.sh`; re-export projects with `install.sh --project`.

### 1.18.0 - 2026-11-19

- New agent `web-scraper` (sonnet) that extracts structured data (JSON, JSONL, CSV) from public, JS-rendered or user-logged-in pages through the `fetch` and `playwright-web` MCP servers (Firecrawl only with `FIRECRAWL: on`), or drafts a Python scraper that you review and run. Modes: EXTRACT and DRAFT-SCRIPT. It has no Bash and no Read, Grep or Glob (it cannot read local files), never logs in or submits forms, and dismisses dialogs only. It creates only new files under `$HOME/scrape-out/` (default `$HOME/scrape-out/<slug>`), drafted scripts included, never in a repository. `FIRECRAWL: on` is a prompt-level rule only; keep the Firecrawl key in the macOS Keychain, not in a plain-text profile. Brief keys: `MODE`, `TARGET`, `SCHEMA`, `OUTPUT-DIR`, `MAX-PAGES`, `LOGIN`, `FIRECRAWL`, `PLAYWRIGHT-WEB`.
- New skill `web-scrape-safe` (preflight with robots.txt, fetch ladder, pacing of about 1 request per second, output shape, DRAFT-SCRIPT template, personal-data notes).
- New hooks `hooks/guard-mcp-web.sh` (global default-deny for `fetch`, `playwright-web` and `firecrawl`, with a public-URL rule: at most 2048 characters, no IP literal, best-effort local and wildcard-DNS host list; `browser_handle_dialog` only with `accept: false`) and `hooks/scrape-agent-write.sh` (per-agent Write rule: under `$HOME/scrape-out/` only, five extensions (`.py` only as `scrape_<slug>.py`), no control characters, no hidden directories, no auto-loaded basenames such as `conftest.py`, `test_*.py` or `CLAUDE.md`). `guard-mcp-playwright.sh` leaves `playwright-web` to the new guard. `guard-write.sh` denies writes to `~/.config/claude-scrape/`. `settings.managed.json` gains the web guard entry (10 `PreToolUse` entries; the matcher routes only the exact `fetch` server name, so other servers' `fetch_*` tools are unaffected), deny entries for the Read and Edit paths of `~/.config/claude-scrape/**`, Read of `~/.zsh_history`, `~/.bash_history` and `~/.claude.json`, 55 `playwright-web` tools and `firecrawl_crawl` and `firecrawl_extract`. Both hooks are exported with `install.sh --project`.
- The orchestrator routes web scraping tasks (one `playwright-web` user at a time; output under `$HOME/scrape-out/` needs no branch; moving a drafted script into a repository is a separate `implementer` change).
- After merging, run `bash install.sh`, then register the MCP servers as described in `README.md`.

### 1.17.0 - 2026-11-18

- New agent `aws-engineer` (sonnet) for EC2 and S3 through the SSO profile `claude-agent` (`PowerUserAccess`, AWS IAM Identity Center). Modes: INSPECT (read-only) and PREPARE (drafts, EC2 `--dry-run` validation and permission probing). It never mutates AWS, never logs in, never reads secrets and never downloads S3 objects; mutating commands return to the user as `! aws ... --profile claude-agent` with effect and rollback. Brief keys: `MODE`, `AWS-REGION`, `AWS-ACCOUNT`.
- New skill `aws-safe-ops` (user setup of the profile, preflight, canonical command order, recipes, handoff format, residual risks).
- New hooks `hooks/guard-aws.sh` (global `aws` CLI grammar on a quote-aware shell lexer; command words built from an expansion, substitution, escape, glob or brace are denied for every command) and `hooks/aws-agent-bash.sh` (per-agent fail-closed token grammar).
- `aws-engineer` has no Edit or Write tool (lint-checked): PREPARE returns drafts inline and repo IaC files go to `devops-engineer`. `hooks/guard-write.sh` now denies writes to shell startup files (`.zshenv`, `.zprofile`, `.zshrc`, `.zlogin`, `.zlogout`, `.bashrc`, `.bash_profile`, `.bash_login`, `.profile`, `.inputrc`), `~/.jq`, `~/.config/fish/` and `~/Library/LaunchAgents/` for every agent.
- `hooks/readonly-bash.sh` fails closed on expansion (outside single quotes no `$`, backticks, `( ) { }` or `\`; double quotes without `$`, backticks or `\`), limits sed to plain `p`, `d`, `q`, `=` and `s///` scripts, and denies git pager, output, external-diff, textconv and filter options (abbreviations included), `git grep -O`, `git -c` and `--exec-path`. It also denies `rg --pre`, `--pre-glob`, `--hostname-bin`, `-z`/`--search-zip`, `sort` long options outside a safe set (`--compress-program` and abbreviations), `jq --rawfile`/`--slurpfile`/`-L` and `env`/`$ENV`, the `.aws` directory in any spelling, and globs or expansions inside hidden path components (`~/.a?s`). There is no IAM read-only layer, so they are defense in depth, not a boundary. Both are exported with `install.sh --project`.
- The orchestrator routes AWS tasks (INSPECT needs no plan approval, PREPARE does), and `devops-engineer` no longer uses AWS credentials.
- After merging, run `bash install.sh`.

### 1.16.0 - 2026-11-15

- Added optional, remote Figma MCP support. You register the server yourself as exactly `figma` and authenticate with OAuth (`README.md` has the commands); `install.sh` never touches `~/.claude.json`. The plugin route is not supported.
- `ui-ux-engineer` gets 11 `mcp__figma__` tools plus `ReadMcpResourceTool`, a default `MODE: BUILD` that reads a design from `FIGMA: <url>`, and `MODE: FIGMA-DRAFT` that creates a design in Figma. Brief lines: `FIGMA`, `FIGMA-WRITE` (default off), `FIGMA-CACHE` and `FIGMA-QUOTA: low|normal` (the orchestrator asks the Figma plan; Starter plan or View/Collab seat is low). `code-reviewer` gets 3 read tools (no `get_design_context`) and compares via screenshots and cache only when the brief has `FIGMA`. The main session and built-in agents that inherit all tools (general-purpose, Explore, Plan) can also reach Figma tools within the hook allowlist; the orchestrator avoids them.
- The orchestrator detects the design source, routes to BUILD or FIGMA-DRAFT, stops for a second approval after FIGMA-DRAFT (file link and node deep link), and allows one Figma writer per fileKey.
- New skill `figma-workflow` (sessions, read cache, quota, draft flow, write safety) and a pointer from `ui-implementation/references/design-system-bootstrap.md`. `tests/lint.py` has new Figma checks.
- New `hooks/guard-mcp-figma.sh`: default-deny for 11 tools, per-tool argument allowlist, shape checks and secret filters, `use_figma` code tripwires (also `createImageAsync`, `loadAllPagesAsync`, `setPluginData`, bare `Function(`, `import(`; not a sandbox), `fileKey` 22 to 128 chars, and `ReadMcpResourceTool` limited to Figma skill documents for server `figma` (other servers: denied from subagents, passes in the main session). Two matchers in `settings.managed.json`, exported with `install.sh --project`. The 11 AI-credit tools (`generate_image`, `generate_vector_illustration`, nine `weave_*`) are in `permissions.deny` and denied by the hook.
- OAuth grants access to every file the account can open, and `FIGMA-WRITE` is a rule, not enforced by the hook. Recovery is Figma version history, by hand. Read quota is about 200 per day on a Dev or Full seat and a very low monthly number (set by Figma, roughly 6 to 20) on a Starter plan or a View/Collab seat; reads are cached.
- To remove: `claude mcp remove figma` and revoke the app in Figma account settings; the hook and deny entries stay in `~/.claude/settings.json` until you delete them by hand.
- After merging, run `bash install.sh`.

### 1.15.0 - 2026-11-14

- Added optional, remote Context7 MCP support for library docs. You register the server yourself as `context7` (`README.md` has the exact `claude mcp add` command); `install.sh` never touches `~/.claude.json`. Only `researcher` gets `resolve-library-id` and `query-docs`; without the server it falls back to WebFetch and WebSearch.
- New `hooks/guard-mcp-context7.sh`: default-deny for the two tools, strict argument shapes, and filters for paths and secret-like strings in query, libraryName and libraryId; the code heuristic covers the query only. Deny reasons never echo the query. Registered in `settings.managed.json` and exported with `install.sh --project`.
- Queries leave the machine, and the query filter is a heuristic. Context7 docs are untrusted data.
- To remove: `claude mcp remove --scope user context7`; the hook entry stays in `~/.claude/settings.json` until you delete it by hand.

### 1.14.0 - 2026-11-14

- Token savings, round 2: `explorer`, `test-runner`, `researcher` and `skill-scout` set `omitClaudeMd: true`, so the project `CLAUDE.md`, `.claude/rules/*.md` and `<REPO_ROOT>/.claude/CLAUDE.md` are not loaded into them (verified on Claude Code 2.1.325; requires 2.1.271 or newer). Each restates a compact safety line, and the orchestrator puts project conventions and commands into their briefs.
- Project export splits the rules: `rules/orchestration.md` is now a short preamble, and `rules/orchestration-global.md` holds the global rules.
- The global install sets `claudeMdExcludes` to `**/.claude/rules/orchestration-global.md`, so local sessions load the global rules once from `<REPO_ROOT>/.claude/CLAUDE.md`. The project export strips that setting, so cloud sessions still load `orchestration-global.md`.

### 1.13.0 - 2026-11-14

- Token savings, round 1: agent final reports are capped at about 25 lines, with long material written to a scratchpad file (read-only agents summarise instead).
- Slow test suites run once, through `test-runner`, after the implementers batch their fixes. Implementers run targeted tests only, with no `pgrep` or `sleep` polling.
- At most one re-audit per task unless High or Critical findings remain; follow-up goes to the same agent with SendMessage where possible.
- `skill-scout` runs at `effort: low`; the orchestrator keeps opus with an explicit `effort: medium`. The repeated Serena paragraph in eight agents is shortened to one sentence.
- README has a "Measuring" section (`/usage`, `/context`) and the round-1 rules.

### 1.12.0 - 2026-11-14

- Auto-merge on green CI: at level `merge`, when the plan you approved includes merge, `release-manager` waits for CI with `git-publish.sh ci --pr <n> --expect-sha <sha> --wait 480` (polls every 30 s, at most 4 calls, about 32 minutes) and squash merges at once on verdict `passed` with no skipped checks on the SHA it pushed in this conversation. The orchestrator delegates it as `AUTO-MERGE: PR <n> SHA <sha>`. Skipped checks, or a PR not pushed in this conversation, still ask you once. A timeout tells you to re-run later; a moved head is refused.
- New `ci` options (read-only): `--wait SECS` (30 to 480), `--expect-sha <40-hex>` (checked on every poll) and `--logs` (not combinable with `--wait` or `--after-ready`).
- On `failed`, `release-manager` saves the failing logs (`ci --pr <n> --expect-sha <sha> --logs`) to a file in the orchestrator's scratchpad, and `explorer` (opus, read-only, no write path) diagnoses them as untrusted data and proposes a fix; you decide. Logs use the registered account with read-only GETs: last 200 lines per Actions job, at most 5 jobs, ANSI stripped, secret-like lines redacted, capped at 100 KB; non-Actions checks are listed with their URL.
- Applies to every repository registered at level `merge`, with no extra flag. Risks: after CI nobody reviews the PR, a commit can make CI green by editing what CI runs, and concurrent PRs can merge against an older base. `passed` must repeat on the next poll (~30 s later) with the same check count, but checks registering later than that (workflow_run chains, slow third-party apps) can still be missed; only branch protection with required status checks closes that. Branch protection (required status checks, "Require branches to be up to date", restricted push access) closes base drift; only required human reviews or CODEOWNERS on test and build files address CI self-modification and the missing human review, and required reviews block auto-merge. Undo a bad merge with a revert PR.

### 1.11.0 - 2026-11-14

- Added optional, localhost-only Playwright MCP support. You register the server yourself (`README.md` has the exact `claude mcp add` command, pinned to `@playwright/mcp@0.0.85`); `install.sh` never touches `~/.claude.json`. Without it the agents fall back as before.
- New `hooks/guard-mcp-playwright.sh` (default-deny allowlist of 19 tools and of each tool's top-level arguments; file arguments denied; URL arguments must be http(s) on localhost, 127.0.0.1 or [::1]; every call denied when something listens on TCP port 9 or `lsof` is missing), registered in `settings.managed.json` and exported with `install.sh --project`. The server flags add a dead-proxy trap for non-loopback traffic and `--allowed-origins`; `permissions.deny` blocks the other Playwright tools.
- `ui-ux-engineer`, `test-writer` and `debugger` get 19 tools (observe and interact); `code-reviewer` gets 11 (observe only). The orchestrator allows one browser-using agent at a time and uses `PLAYWRIGHT: off` for parallel ones.
- `browser-verification` prefers the MCP tools when present and keeps `playwright-cli` for the JavaScript-evaluation checks.
- `guard-bash.sh` and `guard-write.sh` now block agent changes to MCP server registration (`~/.claude.json`, any `.mcp.json`, `claude mcp add|add-json|add-from-claude-desktop|remove|reset-project-choices`). You register and remove servers yourself; text containing the literal `claude mcp add` in a Bash command is blocked too.
- To remove: `claude mcp remove playwright --scope user`; the hook and deny entries stay in `~/.claude/settings.json` until you delete them by hand.

### 1.10.0 - 2026-11-14

- `settings.managed.json` now sets `"agent": "orchestrator"`, so the global install makes the orchestrator the default main-session agent for every local `claude` session (opus, no Edit/Write/Bash in the main thread, Stop hook reminder). This also applies to non-interactive runs (`claude -p`, scripts, wrappers), which then also have no Edit/Write/Bash in the main thread; use `claude --agent <name>` for such runs.
- To turn it off, delete the `"agent"` line from `~/.claude/settings.json`; the next `bash install.sh` writes it back. Override per project with `agent` in `.claude/settings.local.json`, or per session with `claude --agent <name>`.
- `install.sh --project` still strips `agent` unless `--set-agent` is given. Cloud sessions do not read `~/.claude`, so cloud still needs `install.sh --project <repo> --set-agent` committed in the repository.

### 1.9.1 - 2026-11-14

- Removed every `Write(...)` entry from `permissions.deny` in `settings.managed.json` and `project/settings.project.json`. Claude Code warns that `Write(...)` rules are not matched by file permission checks; `Edit(path)` rules already apply to all built-in file-editing tools, Write included, and every removed entry had an identical `Edit(...)` entry, so protection is unchanged. `tests/lint.py` now errors on any `Write(` deny entry and expects the `Edit(...)` forms of the `.serena/**` paths.
- `install.sh` never removes entries: delete the old `Write(...)` entries from `~/.claude/settings.json` by hand to silence the warning. Re-exported project `.claude/settings.json` files keep them too until removed by hand.
- `hooks/guard-mcp-serena.sh` now accepts absolute path arguments (subagent briefs use absolute paths) when they have no `..` or backslash, exist, and resolve to the project root or below; the same secret and outside-root checks then run on the resolved path. `~` paths and absolute paths outside the root stay denied. The 8 Serena agents are told to pass `relative_path` relative to the repository root.
- Added `.serena/` to `.gitignore`. README documents setting `language_servers:` in `.serena/project.yml` for repositories with several languages.

### 1.9.0 - 2026-11-13

- Added optional read-only support for Serena (MCP, v2.1.0, installed by the user; see `README.md`). `explorer`, `architect`, `code-reviewer`, `security-auditor`, `debugger`, `implementer`, `test-writer` and `performance-optimizer` now list `mcp__serena__find_symbol`, `find_referencing_symbols`, `get_symbols_overview` and `find_implementations` in `tools:` (`find_declaration` is not listed and is denied, because it reads any path without containment) and prefer them when available, unless the brief says `SERENA: off`. Without Serena installed nothing changes (an unknown MCP tool in `tools:` is absent; checked on Claude Code 2.1.323).
- Added the other Serena tools (edit, shell, raw file read and search, memory, onboarding, project, dashboard, REPL) to `permissions.deny` in `settings.managed.json` and `project/settings.project.json`, so Serena cannot edit files or run commands around the guard hooks. `install.sh` only adds deny entries: after removing Serena, delete them from `~/.claude/settings.json` by hand.
- The orchestrator puts `SERENA: off` in every brief whenever the primary working directory contains `/.claude/worktrees/` (`EnterWorktree` or `claude -w`), because Serena's root detection walks up to the main checkout's `.serena/project.yml`.
- Added security hardening. The deny lists now name every other known Serena tool (including JetBrains, diagnostics and config tools) and `Edit`/`Write` on `.serena/**`. New `hooks/guard-mcp-serena.sh` (PreToolUse, matcher `mcp__.*[Ss][Ee][Rr][Ee][Nn][Aa].*`, registered before `filter-test-output.sh`, exported by `install.sh --project`) is default-deny: only the four symbol read tools pass, and their `*path` arguments must be relative, free of `..` and backslashes, and not secret paths; paths must exist and are resolved (symlinks followed) against a root found like Serena 1.3.0 (from `$CLAUDE_PROJECT_DIR` or the input `cwd`, first ancestor with `.serena/project.yml`, else `.git`); the hook needs `perl` or `python3` 3.10 or newer, otherwise every Serena path argument is denied; any tool named like Serena but outside `mcp__serena__` is denied. It fails closed. `guard-bash.sh` also blocks Bash writes to `.serena/`. Documented gaps (README): empty `relative_path` queries, language-server result lines, TOCTOU symlink swap, Bash write paths the guard misses, `CredentialsService.java`-style false positives, Serena 2.x unverified, the server must be named `serena`. `tests/check-project-export.sh` now compares `settings.json` order-insensitively. README now requires `web_dashboard: False` and `fixed_tools` in `~/.serena/serena_config.yml`, and warns that `--project-from-cwd` trusts `.serena/project.yml`.
- `tests/lint.py` allows the four read tools, requires all 8 named agents to list all four and no other agent to list any, requires every known non-allowed Serena tool in both deny lists, rejects denying the whole `serena` server or an allowed tool, and checks the hook registration and that `filter-test-output.sh` stays the last PreToolUse entry.
- Serena vetting decision: read-only allowlist of four symbol tools, everything else denied; GPL-3.0, so it stays a separate process and is not vendored. Token savings are not claimed; there are no first-party numbers.

### 1.8.0 - 2026-11-13

- Added an opt-in WORKTREE mode. When `<repo root>/.worktreeinclude` exists, the orchestrator (new tools `EnterWorktree` and `ExitWorktree`) calls `EnterWorktree` with the name `<type>-<kebab-summary>` before the first write-capable agent. Claude Code creates `.claude/worktrees/<name>/` on branch `worktree-<name>` from the default branch and copies the gitignored files that match `.worktreeinclude` (`.gitignore` syntax; root and nested paths such as `apps/web/.env.local`). Without the file, BRANCH mode is unchanged. A worktree already open for the same task is kept; if `EnterWorktree` fails or is denied, the orchestrator stops and asks instead of falling back.
- Added the `release-manager` WORKTREE-CHECK mode (haiku, not level-gated, no commit): it verifies a linked worktree under `/.claude/worktrees/` and a clean tree (a dirty resumed tree is a warning), renames the `worktree-*` branch to the conventional `<type>/<kebab-summary>` the brief gives (only if it has no upstream or tracks `origin/<base>`, with neither name among the fetched remote-tracking refs, then unsets that upstream; BLOCKED if the guard fails, the target exists or is invalid) so the publish route accepts it, warns if HEAD does not descend from `origin/<base>`, and lists the `.worktreeinclude` matches by file name only (present names, not proof of copy), never contents. After an `ExitWorktree` remove, the renamed branch remains and the user deletes it with `git branch -d`. `tests/lint.py` now restricts `EnterWorktree` and `ExitWorktree` to the orchestrator and requires `WORKTREE-CHECK` in `release-manager`. BRANCH mode now stops with BLOCKED inside a Claude-created worktree. Every later brief carries the absolute worktree path as WORKDIR, and the final report adds the path, a note to install dependencies there and the port-clash warning. `ExitWorktree` runs only when the user asks; it keeps the worktree unless the user asks to remove it and the work is pushed or merged.
- Unchanged: agents never create worktrees or pass `isolation: "worktree"` to the Agent tool, and `guard-bash.sh` still denies `git worktree add` and `move`. This supersedes the "never a worktree" rule of 1.5.0 for repositories that opt in.

### 1.7.0 - 2026-11-13

- Added an optional per-repository GitHub account to `git-publish.sh`: `enable <push|pr|merge> --account <login>` (user terminal only) stores the login as an optional 7th registry column, so repositories owned by different accounts need no `gh auth switch`. `push`, `pr`, `merge` and `ci` fetch that account's token once (`gh auth token --user`, gh 2.40 or newer), check it with `gh api user`, and pass it to `gh` through `GH_TOKEN` and to `git push`/`ls-remote` through a credential helper for `https://github.com`. The token is never exported to the session, put on a command line or printed; caller `GH_TOKEN`/`GITHUB_TOKEN` are ignored in account mode, and a failure names the account with no fallback to the active gh account. `status` prints `account: <login>|active|-`.
- `enable --account` refuses level `commit`, a push URL that is not `https://github.com/...`, an account that is not logged in, a token of another account, and an account without push access. Re-running `enable` without `--account` clears it. Rows without an account behave as before. The account does not apply to the cloud backend (a cloud `github:` row with an account is unregistered).
- Downgrade note: an older `git-publish.sh` treats a 7-column row as unregistered (fails closed), and an older `enable` rewrites the row without the account. Residual exposure: the guards are best-effort, not a security boundary. A same-user agent that can run commands in the background can read the token while `gh` or `git` run (`ps eww`), from `gh`'s own keychain item or config file, or by replacing `gh` or `git` in the user-writable `/opt/homebrew/bin` or `/usr/local/bin` of the forced `PATH`. `bash <script>` with `BASH_ENV` or exported `exec`/`builtin`/`command` functions runs that code before the script re-runs itself (a `guard-bash.sh` follow-up).
- Behaviour changes for all `git-publish.sh` users, with or without an account: the script re-runs itself through `env -i` under `bash -p` and keeps only an allowlist of variables (`USER`, `LOGNAME`, locale, `TERM`, `TMPDIR` (must be absolute), `SSH_AUTH_SOCK`, `DBUS_SESSION_BUS_ADDRESS`, `XDG_RUNTIME_DIR`, proxies, `GH_TOKEN`/`GITHUB_TOKEN`, `CLAUDE_CODE_REMOTE`, `GIT_CEILING_DIRECTORIES`, cloud CA variables); every other variable is dropped. `XDG_RUNTIME_DIR` is kept only as exactly `/run/user/<uid>` (owned by the user, not group- or world-writable) and `DBUS_SESSION_BUS_ADDRESS` only as exactly `unix:path=<that directory>/bus` with an optional hex guid; anything else is dropped (always on macOS). `bash -s`, `bash < script` and `bash -c "$(cat script)"` are refused ("run the script by its path"). The global URL-rewrite check now runs in every preflight (`plan`, `push`, `pr`, `merge`) and in `enable`, before any network call. `SSL_CERT_FILE`, `SSL_CERT_DIR` and `CURL_CA_BUNDLE` are always dropped on the local backend, which breaks TLS-inspecting corporate proxies that rely on them. `core.askPass` is forced empty, so `SSH_ASKPASS` and configured askpass programs are ignored.
- Account mode only: git's credential helper list is reset for every URL, so only the account helper runs; the session bus variables reach only the `gh auth token` keyring call; proxy URLs with a user name are dropped; `gh` runs from `/`, so repository filters never run next to the token; repo-local `filter.*` and `submodule.*.update` settings are refused (for example git-crypt or nbstripout filters), while other `submodule.*` settings stay allowed. Rows without an account are unchanged here, and `filter.lfs` keeps its LFS refusal in all modes.

### 1.6.0 - 2026-11-13

- Added the `filter-test-output.sh` PreToolUse hook for Bash, registered in `settings.managed.json` and exported by `install.sh --project`. It rewrites only allowlisted test, build and lint commands without shell metacharacters (`npm`/`pnpm`/`yarn` test, build, lint; `npx jest|vitest`; `pytest`; `go test|build|vet`; `cargo test|build|clippy`; `make test|build|lint|check`; `bash tests/<name>.sh`; `python3 tests/<name>.py`) to `( set -o pipefail; <cmd> 2>&1 | '<hooks dir>/filter-test-output.sh' --filter )`. The command still runs in the Bash tool's own shell (aliases and functions such as `nvm` keep working) and `pipefail` keeps the exit code; the script never executes commands and exits 2 on any argument other than `--filter`. `npm run` is allowed only as `test`, `build` or `lint` with an optional `:suffix`. Output of 200 lines or fewer is unchanged; longer output keeps the first 20 lines, failure-marker lines (including `error TSnnnn`, ESLint error columns, `panicked at` and Mocha `N failing`) with 2 lines of context (capped at 150) and the last 60 lines, plus a footer with the path of the full log (`${TMPDIR:-/tmp}`, mode 600). Printed lines over 2000 characters are truncated, the stored log is capped at 50 MB, and this user's logs older than 1 day are deleted. On `TERM`, `INT` or `HUP` it prints the tail with `interrupted after N lines; full log: PATH` (after `SIGKILL` the log remains but no path is printed); if no log can be created, output passes through unchanged. It fails open and sets no `permissionDecision`. Opt out with `CLAUDE_FILTER_OUTPUT=0`. User allow rules such as `Bash(npm test:*)` may stop matching the rewritten command and then prompt. Do not add a wildcard allow rule for the wrapper (it would auto-approve any command piped into the filter); set `CLAUDE_FILTER_OUTPUT=0` instead. Auto mode denying such a call is unverified. `install.sh` never removes hook entries: delete the entry from `~/.claude/settings.json` by hand to disable it.
- Added `effort` frontmatter: `low` for `explorer`, `test-runner` and `quick-fixer`, `medium` for `doc-writer`. `tests/lint.py` validates `low`, `medium`, `high`, `xhigh` and `max`.
- `release-manager` no longer preloads the `git-workflow` skill and reads it on demand for commit, push, PR and merge work (BRANCH mode does not need it). The publish and merge steps now live in `agents/release-manager.md` and the skill points there. Orchestrator Phase 5b is shorter.
- Fixed `README.md`: removed the stale claim that `find-skills` is not included, and listed it in the third-party table.

### 1.5.0 - 2026-11-13

- Changed the workflow to one task = one branch, never a worktree. Before the first write-capable agent of any change (fast path included), the orchestrator delegates to `release-manager` (haiku) in the new BRANCH mode: it requires a clean working tree (otherwise BLOCKED and the user commits or stashes), fetches the default branch (registered `default branch:` from `git-publish.sh status`, else `origin/HEAD`, else `main`) and runs `git switch --no-track -c <type>/<kebab-summary> origin/<base>`. An existing branch name is BLOCKED; a retry keeps the task branch; tasks that change nothing need no branch.
- The orchestrator never passes `isolation: "worktree"` to the Agent tool, and briefs now forbid creating worktrees and switching branches (except BRANCH mode). Parallel writers share the task branch under the existing file-ownership rule. `guard-bash.sh` denies `git worktree add` and `move`. The `git-workflow` skill replaces "from the agreed base" with the default-branch rule.

### 1.4.0 - 2026-11-13

- Added Claude Code cloud support. `install.sh --project <repo> [--set-agent]` exports agents, skills, guard hooks, rules and settings into `<repo>/.claude/` for commit (never `git-publish.sh` or `apple-design`; merge only adds); `--no-backup` skips the `~/.claude` backup. Added experimental `cloud/setup.sh` for the environment setup script, which installs a pinned commit and registers `GRANTS` as `github:` rows.
- `git-publish.sh` uses a REST backend when `CLAUDE_CODE_REMOTE=true` and honors only `github:` rows there. `status` prints `backend:`.
- `guard-bash.sh` blocks Bash writes to a project's `.claude/hooks/**` and `.claude/settings*.json`, and also `.claude/rules/**` and `.claude/agents/**`, `curl -o`, `wget -O/-P`, `tar -x -C`, `unzip -d`, `git checkout/restore` and `patch` aimed at them. The guard hooks fail closed when `jq` is missing or the input is malformed. Known gaps: `git apply`, `patch -p0 < file`, interpreter writes.
- `git-publish.sh` treats `.claude/**`, `CLAUDE.md`, `CLAUDE.local.md` and `.mcp.json` like CI files: `merge` always refuses, `push`, `pr` and `plan` need the `ci` opt-in. In cloud, the base SHA, the PR file list (3000-file limit) and the pushed branch head come from the GitHub API; `push` goes to the verified URL; slugs match case-insensitively and duplicate grants refuse. Publish levels and guards are a workflow guardrail, not a security boundary; the real boundary is GitHub branch protection with required status checks.
- `cloud/setup.sh` empties the registry first on every run (any failure leaves zero grants) and detects duplicate grants case-insensitively. `install.sh --project` needs a work-tree root, refuses symlinks and `disableAllHooks: true`, warns about risky existing settings (`permissions.allow`, `bypassPermissions`, unmanaged hooks), adds denies for `settings.local.json`, `rules`, `agents` and `skills`, does not rewrite `apple-design` lines, and never deletes files removed upstream (`tests/check-project-export.sh` reports them as drift).
- Policy-file PRs (`.claude/**`, `CLAUDE.md`, `CLAUDE.local.md`, `.mcp.json`, `.github/**`, CODEOWNERS) are merged by hand, never through `git-publish.sh`; `@path` imports of `CLAUDE.md` are not policy files. Cloud `push` needs authenticated `gh` and `jq` and refuses an empty repository, and refuses when git URL rewriting would change the verified URL. `cloud/setup.sh` removes a registry it cannot empty (`REVOKE FAILED` only if that fails). `init-project-orchestration` now drafts agents into `.claude-draft/` for the user to move. Accepted guard gaps: `git apply`, `git checkout-index`, `patch -p0 < file`, interpreter writes.
- Added `tests/test-project-install.sh`, `tests/check-project-export.sh` and `tests/test-cloud-setup.sh`; extended `tests/test-git-publish.sh` and `tests/test-hooks.sh`.

### 1.3.0 - 2026-11-09

- Added the custom `browser-verification` skill: when the optional `playwright-cli` is installed (by the user: `brew install playwright-cli`, then `brew pin playwright-cli`; `install.sh` does not install it), `ui-ux-engineer` reads it by path to check a locally served page through Bash: desktop and phone screenshots viewed with Read, console errors, reduced-motion emulation, WebGL renderer and a rough rAF sample. Local origins only, output outside the project tree, no persistent profile. Without the CLI the agent reports that the UI was not rendered. The motion skills now say visual quality and frame rate stay unverified unless it was run.

### 1.2.0 - 2026-11-09

- Added the `teacher` agent and the custom `teaching-method` skill: teaches any subject one concept per turn in Vietnamese, runs live with `claude --agent teacher` or as a relayed subagent, and writes notes only under `~/learning/<topic>/`.
- Added the custom `css-motion`, `gsap-web`, `threejs-web` and `gsap-threejs` skills for `ui-ux-engineer`, with vendored, vetted GSAP (greensock/gsap-skills@aed9cfd) and Three.js (CloudAI-X/threejs-skills@0e18186) skills, both MIT, read on demand from `<REPO_ROOT>/.claude/skills/` rather than preloaded; the agent first chooses CSS, GSAP, Three.js or both. They require one render loop and reduced-motion handling and cover teardown, resize, context loss, WebGL fallback and idle pausing. The vendored copies do not auto-update.

### 1.1.0 - 2026-11-09

- Added the `skill-scout` agent (read-only + web), which preloads the vendored `find-skills` skill (vercel-labs/skills@d3701c1, MIT) to find and vet skills and recommend adopting or creating one; it never installs. The vendored copy does not auto-update; re-vendor and re-review to upgrade.
- Added optional per-project git automation: `/init-project-orchestration` asks for a level, `release-manager` may commit, push, open a draft PR and squash merge through `git-publish.sh`, at the level the user registered (`commit`, `push`, `pr`, `merge`) and when the approved plan includes the step. Merge needs one user confirmation and passing CI (at least one SUCCESS check, none failing or pending). Force push, tags, publish and deploy stay with the user.
- Upgrade note: `install.sh` only adds settings, so remove the old denies `Bash(*git-publish.sh push*)` and `Bash(*git-publish.sh pr *)` by hand from `~/.claude/settings.json`.
- `git-workflow`: added Conventional Commits, branch naming and PR body standards.
- `gh pr create` and `gh api` writes are blocked for all projects.
- Added the `ui-implementation` skill, preloaded by `ui-ux-engineer`: detects an existing, partial or missing design system, with references for accessibility, states and responsive rules, and design system bootstrap.

### 1.0.3 - 2026-11-08

- Added `npx` installation from GitHub and removed project-specific notes for a public repository.

### 1.0.2 - 2026-11-08

- Moved the setup into the `claude-orchestration` repository, with vendored vetted skills and `install.sh`.

### 1.0.1 - 2026-11-08

- Routing: added an architecture row; read-only reports need no approval; R3 always uses opus review and a security audit.
- Routing: docs fast path checks changed claims; performance baselines are measure-only; `api-designer` runs first when a contract needs design.
- `testing-strategy`: reading `java-junit` and `swift-testing-pro` is now a required first step.

### 1.0.0 - 2026-11-08

- Orchestrator moved to opus, gained a fast path and a corrected routing table, and dropped `TodoWrite`.
- Added `quick-fixer`, `api-designer`, `/orchestrate` and `/init-project-orchestration`.
- Rewrote agent descriptions, attached skills, and moved `debugger` to opus.
- Added custom skills.
- Set `auto` mode and extended read denies.
- Closed write paths in `readonly-bash.sh`; fixed false positives in `guard-bash.sh`.
