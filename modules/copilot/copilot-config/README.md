# Personal Copilot CLI config

Copilot CLI **1.0.98**, alongside OpenCode. Native settings, native remembered
permissions, the existing Smokescreen plugin and the upstream **CC Safety Net
2.8.1** Copilot hook. No brain adapter, Copilot launcher wrapper, custom approval
classifier or generated application settings.

## Files

- `settings.json` → `~/.copilot/settings.json`: model/UI preferences, native local
  marketplace and plugin enablement, upstream `preToolUse` hook.
- `copilot-instructions.md` → `~/.copilot/copilot-instructions.md`: short personal
  preferences, including `/tmp/ai`, Nix comma and qsv.
- `home.nix`: packages, environment defaults and mutable links.
- `../cc-safety-net.nix`: pinned, hash-verified upstream npm distribution packaged
  as an executable. Its bundled hook needs no npm download during tool execution.
- `check.sh`, `check-native.mjs`: offline configuration/discovery and guard tests;
  neither file participates in normal permission decisions.

Authentication/legacy `config.json`, remembered approvals in
`permissions-config.json`, `mcp-config.json`, sessions and plugin registries stay
**app-owned**. No personal MCP server is provisioned for Copilot.
Never link or commit credentials. Normal Copilot commands may update mutable
settings, including saved URL approvals; review diffs for private hostnames.

## Permissions: native approval with memory

The default is `defaultPermissionMode: "manual"`, not YOLO or an LLM approval
judge. Recognized read-only operations generally run automatically. Other calls
ask; choose **don't ask again in this repo/directory** when appropriate. Copilot
stores those grants in `~/.copilot/permissions-config.json`, scoped to the Git
root or working directory. URL approvals are global entries in `allowedUrls` in
`settings.json`. Review the scope offered by the prompt before accepting it.

CC Safety Net runs independently before tool calls. Passing the guard emits no
approval override: Copilot's own checks and remembered decisions still apply.
Recognized destructive commands and explicit secret paths are hard-blocked.
Remembering an approval does not override an active guard denial.

This intentionally does **not** copy OpenCode's allow-by-default shell profile:

- OpenCode-style ordered `allow`/`ask`/`deny` rules are not personal Copilot
  settings. Copilot's `permissions.allow/ask/deny` keys are enterprise-managed.
- There is no custom personal permission hook or copied command allowlist.
  Use native remembered grants or explicit `--allow-tool`/`--deny-tool` flags.
- Ordinary deletion, pushing and redirects can pass the guard and then require
  native approval. Once remembered, their matching scope may run without asking.
  They are not mandatory personal `ask` floors as in the OpenCode profile.
- OpenCode's native per-file secret and lockfile denials are not reproduced.
  For example, the guard permits `service.env` reads and `Cargo.lock` edits;
  native read/write permissions decide. Shell execution is not generally
  constrained by file-tool approvals, and recursive searches can expose secrets.
- Copilot normally allows the system temporary directory, not only `/tmp/ai`.
  `/tmp/ai` is the personal workspace convention, not OS-level containment.
- Neither native approvals nor the guard are a sandbox. Project configuration can
  disable hooks. Upstream documents that hook crashes/nonzero exits block calls,
  but hook timeouts or invalid output can let them proceed. Keep the executable
  on PATH, inspect `/hooks`, and do not treat this as an enterprise security policy.

The shared standard policy is `~/.cc-safety-net/policy.json`, using the **same
source** as OpenCode's `safety-net/policy.json`: Strict, worktree relaxations off,
SSH/GnuPG/history deny paths. Either Nix module can own that identical link.
`CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1` prevents project Safety Net policies from
weakening it; this does not prevent Copilot itself from disabling hook execution.
No live OpenCode settings or plugins are modified by this module.

## Team brain: native, live and separate

`extraKnownMarketplaces` registers `~/projects/smokescreen-artificial-brain` as a
local-directory marketplace. `enabledPlugins` enables the existing
`smokescreen-artificial-brain@smokescreen-artificial-brain` plugin. Copilot reads
it **live without copying**, including the `smokescreen-dev` agent and six skills.
No network marketplace registration or plugin-install command is needed for this
local setup. The personal OpenCode adapter is not used.

The clone must already exist. `SMOKESCREEN_BRAIN_DIR` defaults to that same
projects path. If relocating it, change **both** the marketplace path in
`settings.json` and the environment variable; native Copilot is not given a
custom brain-directory resolver. The team resources retain their shared
`~/ws/smokescreen-artificial-brain` fallback when the variable is absent.

Select `smokescreen-dev` when wanted, for example:

```bash
copilot --agent smokescreen-dev
```

The native plugin includes the team's existing startup-sync hook; this setup
does not rewrite or suppress it. Normal sessions can therefore invoke that hook.
The offline checks below do not start a session or execute the sync hook.

The private `all_confluence`, `all_zuul` and `sw_dev` MCP servers still need your
team's endpoints and authentication. They are not fabricated here. Keep their
configuration in the app-owned `~/.copilot/mcp-config.json` as needed; never
commit tokens. Native web tools do not expand the shared agent's explicit tool
allowlist.

## Research

Copilot uses its native web search and URL-fetch tools, subject to account and
organization policies and the selected agent's tool permissions. No web-tool
exclusion flags or local search-provider credentials are configured. Native
search is hosted, not local/offline retrieval; queries derived from conversation
context may disclose sensitive information.

DonSeTch is not configured or preferred in Copilot. It remains unchanged in
OpenCode and the other personal agents. Copilot's configuration has no dependency
on the DonSeTch executable supplied by Pi.

The default disabled built-in browser plugin is not enabled by these settings;
native search does not require enabling that browser plugin.

## Context and other defaults

- `gpt-6-luna`, `contextTier: "default"` and `planContextTier: "default"`. Both
  normal sessions and plan mode explicitly use their model's normal context tier.
  These are catalog-defined tiers, not arbitrary numeric token caps; OpenCode's
  custom 272,000-token metadata is not copied.
- `footer.showContextWindow: true` keeps context usage visible. Use `/context` for
  details and `/compact` to summarize conversation history when needed.
- Interactive mode; visible reasoning, dim theme, no startup banner or scrollbar.
- Remote session export/control off. This is not a blanket claim that all product
  telemetry is disabled; optional OpenTelemetry content capture is not enabled.
- Auto-update downloads off. `COPILOT_AUTO_UPDATE=false` also prevents an already
  downloaded CLI from silently replacing the Nix-installed version at startup.

## Activate deliberately

Nix installs `github-copilot-cli`, jq, qsv and the pinned Safety Net executable.
Package ownership moves out of `modules/programs.nix` into this module. OpenCode,
Pi and Neovim are not replaced. New files are not staged automatically; until
tracked, use a `path:` flake for evaluation/builds.

Before switching Home Manager, back up/reconcile existing `~/.copilot/settings.json`
and `copilot-instructions.md` to unused backup names. Settings already exist on
this machine, so activation needs that reconciliation. Keep `config.json`,
`permissions-config.json` and any app-owned `mcp-config.json` in place. Review all pending changes:
a Home Manager switch also applies unrelated changes, including Neovim.

After an intentional switch, launch from an environment with these defaults. In
an already-open terminal, explicitly export them before starting Copilot:

```bash
export SMOKESCREEN_BRAIN_DIR="$HOME/projects/smokescreen-artificial-brain"
export CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1
export COPILOT_AUTO_UPDATE=false
command -v cc-safety-net copilot
copilot plugin list
copilot mcp list
copilot
```

Inspect `/hooks` in an interactive session to confirm Safety Net is enabled.
Existing sessions do not acquire a new environment. Existing Copilot authentication
remains independent of OpenCode/Pi; use `copilot login` if necessary.

Without Nix, install Copilot, jq, qsv, Node.js 22+ and `cc-safety-net@2.8.1` with
your preferred package manager, then create the same standard file links and
exports. The Safety Net policy is needed too; copying/linking the
existing reviewed policy is enough—do not run an installer over live config.

## Check without activation or inference

With `copilot`, `cc-safety-net` 2.8.1, Node and jq on PATH:

```bash
bash ~/nix-work-config/modules/copilot/copilot-config/check.sh
```

The script uses disposable copies and real symlinks, an isolated HOME/COPILOT_HOME,
isolated caches/audit logs and `COPILOT_OFFLINE=true`. It defaults to `/tmp/ai`;
`TMPDIR` can override the test scratch root. It verifies settings read by Copilot,
the context tier/footer defaults, live native plugin discovery, all six skills,
global instructions and the absence of a DonSeTch MCP registration.
It also validates settings/hook discovery with the installed CLI's native schema
and invokes the real upstream hook on synthetic payloads. Sample shell commands
are **never executed**. The private native-schema test targets the packaged JS
CLI layout (validated on 1.0.98) and may need updating with future CLI versions.

This does not test model execution, the interactive remember-approval UI, live MCP
connectivity or the team startup-sync hook. No model, research, team service or
brain-sync operation is invoked. Artifacts remain in the printed private workspace;
no live credentials, approvals, configuration, session or service is changed.
