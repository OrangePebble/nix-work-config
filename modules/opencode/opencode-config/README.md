# Personal OpenCode config

Standard OpenCode **2.1.1** files with mutable symlinks, like the Pi setup.
Personal approvals use native ordered rules in `opencode.jsonc`. The pinned
**CC Safety Net 2.8.1** plugin adds a separate pre-execution veto in **Strict** mode.
No generated Nix settings or personal permission-rewriting plugin is used.

```text
modules/opencode/
├── default.nix
└── opencode-config/
    ├── home.nix                 # packages, environment defaults, mutable links
    ├── opencode.jsonc           # models, MCP, plugins and native permissions
    ├── cli.json                 # terminal appearance and permission prompts
    ├── AGENTS.md                # personal instructions
    ├── safety-net/policy.json   # ordinary upstream CC Safety Net user policy
    ├── permissions-check.jq     # ordered-policy assertions; not runtime code
    ├── safety-check.mjs         # published V2 hook fixtures; not runtime code
    └── check.sh                 # isolated portable test; no Nix evaluation
```

## Permissions: approval plus a safety veto

| Native OpenCode rule | CC Safety Net | Result |
| --- | --- | --- |
| `allow` | passes | Runs without a permission prompt |
| `ask` | passes | Asks you |
| `allow` or `ask` | blocks | Blocked, not an approvable prompt |
| `deny` | either | Blocked |

CC Safety Net is deterministic, not a model reviewer. Its own `allow` means no
blocking rule matched, **not** that OpenCode should approve the command. Strict
mode blocks certain unverifiable forms, but is not a whitelist of safe programs.
The plugin supports OpenCode 2.0.6+; activation was verified on the installed 2.1.1.

### Shell: allow by default, with targeted consent

The shell section is now **one default allow plus approval exceptions and a bare
`printenv` denial**, not a copy of Pi's command allowlist. The old 306-pattern shell
snapshot and commented-out allows have been removed. Pi itself is unchanged.

```jsonc
{ "action": "shell", "effect": "allow", "resource": "*"},
// Later specific asks/denials win; CC Safety Net can independently veto a call.
```

Unlisted shell commands are eligible to run without a shell permission prompt.
This deliberately includes scripts, test/build tools, `jq`, Bazel queries, clones,
ordinary `git -C` inspection and reader wrappers such as `timeout 5 git status`.
It is **not Pi-equivalent** and no longer requires approval for every unfamiliar
program. Other native checks, including outside-directory checks, still apply.

The native exceptions retain consent for gaps and personal preferences:

- Ordinary deletion/moves/copies, `tee`/`truncate`, Git commits/pushes and privilege
  elevation. Safety Net blocks selected dangerous variants, not every ordinary
  mutation or publish operation. Leading wildcards also match common wrappers
  and executable paths; `timeout 5 rm source.txt` still asks, while reader wrappers
  need no blanket approval rule.
- Explicit redirects (`<`/`>`), dynamic text (`$` and backticks), output flags and
  `.env`-looking text. Strict does not generally reject these forms.
- Known execution/write switches in inspection tools: `fd`, `find`, `rg`, `file`,
  `date`, Git helpers/config overrides, Clangd query drivers, `tar`, and selected
  qsv modes.
- Guard/config management and explicit environment dumping. Bare `printenv`
  remains denied; argument-taking `printenv` and bare `env` ask.

These are **raw-text heuristics, not an argument-aware security boundary**.
Quoted text can produce false positives, and quoting/indirection or a different
program can miss a rule. The exceptions do not enumerate all mutations, network
operations or ways to read secrets. Arbitrary scripts and implicit tool writes can
run without approval. Process environment can be exposed through other programs
(for example `jq -n env`); the `printenv` rule is not general environment isolation.
A shell write can bypass the native `edit` action's lockfile denial technically;
instructions prohibit using shell/scripts to evade file-tool approvals/denials,
but this is not filesystem enforcement. Use an OS sandbox for that guarantee.

### File tools and other retained rules

- Native secret-file denials and lockfile edit denials remain unchanged.
  `.env.example` may be read, not edited; the exception does not override
  private-directory denials. The `/dev/null` exception remains; disposable workspace
  grants use the client-neutral `/tmp/ai`.
- Pi `write`/`edit` both map to native `edit`. Pi `path` denies become `read`/`edit`
  rules, not cross-tool filesystem containment. Bidirectional `simulation_outputs`
  outside-directory grants remain; read-only outside-directory exceptions stay
  commented because OpenCode has no directional equivalent.
- Native content grep remains enabled, with CC Safety Net checking explicit paths.
  **Recursive searches are not guaranteed to filter secret results.** This is a
  pragmatic grant, not a confidentiality boundary.
- Pi-specific Bazel path-parser workarounds and the unsupported `open_for_user`
  grant remain visible but inactive. Web research uses DonSeTch only: native
  `websearch` is disabled with `"websearch": false`, and both native `websearch`
  and `webfetch` actions are explicitly denied. DonSeTch's four MCP tools remain
  granted subject to the selected agent's role; there is no native web fallback.
- The general default for actions **other than shell** is still `ask`, with the
  existing explicit tool grants. The brain adapter's role guard is unchanged.

One rule per line; fields are `action`, `effect`, then unpadded `resource`, with no
space before `}`. `// prettier-ignore` before the permissions property preserves
this layout in Prettier/prettierd. No Neovim formatter changes are required.

### Safety Net policy and limits

The standard user file is `~/.cc-safety-net/policy.json`. It selects Strict mode,
leaves worktree relaxations off, and adds explicit deny paths for SSH/GnuPG and
shell history. The environment default `CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1`
prevents project policy from weakening it; upstream has no equivalent policy-file
field. This user policy is shared by other CLIs **if** they also load CC Safety Net.
The existing Pi permission extension is not replaced or supplemented here.

A policy edit applies to subsequent calls. OpenCode cannot edit Safety Net's
protected policy through its guarded tools; edit it yourself. Keep audit logs and
caches out of this checkout. Do not run upstream's installer against live config
just to reproduce this setup: the pinned native plugin entry already installs it.

Important limits, confirmed by fixtures:

- The guard blocks `.env` reads, recognized keys, wrapped destructive Git operations,
  and certain dynamic execution. A denial cannot be approved through OpenCode's
  permission prompt; a deliberate policy change or a separate manual action is
  needed instead.
- The guard alone permits `xargs rm`, ordinary redirects, `git diff --output`,
  `cat "$TARGET"`, `cat service.env`, and lockfile edits. The native mutation,
  redirect, dynamic-text, `.env`-text and edit rules supply the corresponding
  approval/denial checks. CC Safety Net's `.env` family is narrower than Pi's
  `*.env` pattern.
- Raw-text native guards are heuristics: harmless quoted characters can prompt,
  and they do not prove every indirect write/read is safe. OpenCode treats `cd`
  specially through outside-directory checks rather than normal shell rules.
- Neither layer is an OS sandbox. Arbitrary programs, recursive search results,
  generated code, unknown wrappers, implicit tool writes and network access can
  exceed what the rules infer. Approved shell execution is not generally constrained
  to `/tmp/ai`, and lockfile denials are not universal filesystem enforcement.
- A plugin that fails to load protects nothing. Our check requires actual active
  status. Runtime hook errors block a call, but upstream invalid-policy recovery
  may fall back to defaults; inspect status/diagnostics after policy edits.
- The separate brain adapter remains unchanged, including its shared-role
  allowlist guard. CC Safety Net does not add tools to that role.

Upstream: [integration](https://ccsafetynet.com/docs/installation/opencode),
[policy](https://ccsafetynet.com/docs/configuration/policy),
[limits](https://ccsafetynet.com/docs/guides/known-limitations).

## Nix installation

`home.nix` installs OpenCode, `jq` and `qsv`. OpenCode is not also installed by
`modules/programs.nix`. Mutable symlinks target:

- `$XDG_CONFIG_HOME/opencode/opencode.jsonc`
- `$XDG_CONFIG_HOME/opencode/cli.json`
- `$XDG_CONFIG_HOME/opencode/AGENTS.md`
- `~/.cc-safety-net/policy.json`

It exports defaults for `SMOKESCREEN_BRAIN_DIR` (the projects checkout) and
`CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY`. There are no OpenCode configuration-injection
environment variables. Standard file discovery loads the configuration.

Before activating, back up conflicting files to unused names and reconcile wanted
settings. The existing app-owned `cli.json` has not been replaced. Review both
`opencode.json` and `opencode.jsonc` if present, since OpenCode can load both, plus
any existing Safety Net user policy. Credentials and `service.json` remain private,
app-owned files. The policy link and new environment default require a one-time
Home Manager switch; later content edits need no rebuild.

New files are not staged automatically. A normal Git flake needs them tracked;
a `path:` flake includes the local files for a trial. After reviewing **all** pending
Home Manager changes, activate in your usual way, or:

```bash
home-manager switch --flake "path:$HOME/nix-work-config#pedro"
```

This applies unrelated pending changes too, including Neovim. No activation was
performed while creating or testing this setup.

## Installation without Home Manager

Install OpenCode, `jq`, `qsv` and DonSeTch with your preferred package manager.
Node.js 22+ and npm are needed for the adapter dependencies and validation. Keep
the shared brain and personal adapter as separate checkouts:

```text
~/projects/smokescreen-artificial-brain/
~/projects/smokescreen-artificial-brain-opencode/
```

```bash
npm ci --ignore-scripts --prefix ~/projects/smokescreen-artificial-brain-opencode
```

After backing up conflicts, symlink `opencode.jsonc`, `cli.json` and `AGENTS.md`
from this directory into `${XDG_CONFIG_HOME:-$HOME/.config}/opencode/`, and
`safety-net/policy.json` into `~/.cc-safety-net/policy.json`. Do not overwrite an
existing policy without review. Export these in your shell/login configuration:

```bash
export SMOKESCREEN_BRAIN_DIR="$HOME/projects/smokescreen-artificial-brain"
export CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1
```

Remove a stale `CC_SAFETY_NET_HOME` override or reconcile its policy location;
`CC_SAFETY_NET_LEVEL` and other upstream flags can also affect the policy.
`{env:HOME}` is native OpenCode substitution. Adjust the adapter path if needed;
DonSeTch resolves from `PATH`. OpenCode installs the pinned Safety Net package on
load. No custom wrapper or global npm installation is required. Review `/tmp/ai`
and Nix-comma conventions in `AGENTS.md` when adapting to another system.

## Editing and use

Content edits need no Nix rebuild; package/environment/symlink changes do. Restart
OpenCode to reliably reload application config/plugins. Upgrading Safety Net means
changing the pinned version and reviewing/re-running its regression fixtures.
Application settings may write back through mutable links, so review source diffs.

Use a fresh login shell after changing environment defaults. Remove stale
`OPENCODE_CONFIG`, `OPENCODE_CONFIG_CONTENT`, `OPENCODE_CLI_CONFIG_CONTENT` and
`OPENCODE_CONFIG_DIR` overrides. Save work before restarting the existing service:

```bash
opencode service restart
opencode api plugin.list
opencode
```

Confirm the `cc-safety-net` row has `state.status: active` and version `2.8.1`.
Build is the default agent. Select `smokescreen-dev` for team-brain workflows.
Copilot authentication is independent of Pi; use `opencode auth login` if needed.
No tokens are copied. The team clone must exist. No startup brain-sync hook is
installed; shared skills retain their own sync script.

## Other retained defaults

- Copilot defaults to `gpt-6-luna`; it and `gpt-6.1-sol` advertise a 272,000-token
  context ceiling. This is client budgeting, not a billing guarantee. Other
  Copilot models remain selectable.
- Native Code Mode and DonSeTch research remain available. DonSeTch still comes
  from the existing Pi installation during this trial; decouple it before removing
  Pi. Code Mode's nested tools keep their checks; direct HTTP is not an OS sandbox.
- Sharing/update checks are disabled. The dark theme, wrapped diffs and visible
  reasoning remain; custom Pi UI and Neovim integration are not ported.
- Team MCPs (`all_confluence`, `all_zuul`, `sw_dev`) still need private endpoints and
  authentication. PR creation remains approval-gated and brain-only by instructions,
  not by inspecting repository arguments. Never commit credentials.

## Validation without activation

```bash
bash ~/nix-work-config/modules/opencode/opencode-config/check.sh
```

The test uses disposable copies, real symlinks, isolated XDG and Safety Net state,
isolated package caches and a password-protected localhost server. Package downloads
may use the network. OpenCode itself parses the JSONC. The check verifies the pinned
plugin actually activates, effective native rules across discovered profiles, six
skills, native web-tool disablement and DonSeTch connectivity.

It then exercises the exact downloaded plugin's V2 callbacks in a **minimal mocked
SDK context**, covering ordinary commands, wrapped denials, native-covered gaps,
file tools, limits of the allow-by-default policy and an attempted project downgrade. This is pre-execution hook coverage,
not an end-to-end agent/model tool-execution test. No sample command, research tool,
team service or model is invoked. The separate adapter's 14 tests run afterward.
The server stops on exit; artifacts remain in the printed private scratch directory.
The default scratch root is `/tmp/ai`; set `TMPDIR` to use another location.
Live OpenCode config, credentials and its existing service are not modified.
