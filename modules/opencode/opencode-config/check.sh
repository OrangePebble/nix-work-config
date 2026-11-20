#!/usr/bin/env bash
# Test standard symlinked OpenCode config without Nix, activation, or model calls.
set -euo pipefail

tmp_source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Honor the caller's scratch root for portable/isolated validation.
tmp_scratch_root=${TMPDIR:-/tmp/ai}
mkdir -m 700 -p "$tmp_scratch_root"
tmp_scratch_root=$(cd -- "$tmp_scratch_root" && pwd)
tmp_workspace=$(mktemp -d -p "$tmp_scratch_root")
printf 'Isolated test workspace: %s\n' "$tmp_workspace"

jq -e . "$tmp_source_dir/cli.json" > /dev/null
jq -e '.version == 1 and .safety.level == "strict"' "$tmp_source_dir/safety-net/policy.json" > /dev/null
mkdir -p "$tmp_workspace/source" "$tmp_workspace/work" "$tmp_workspace/config/opencode" "$tmp_workspace/runtime" "$tmp_workspace/safety-home"
# Test real symlinks to disposable copies, so even client rewrites cannot alter
# the source config or the user's existing OpenCode state.
cp "$tmp_source_dir/opencode.jsonc" "$tmp_source_dir/cli.json" "$tmp_source_dir/AGENTS.md" "$tmp_workspace/source/"
ln -s "$tmp_workspace/source/opencode.jsonc" "$tmp_workspace/config/opencode/opencode.jsonc"
ln -s "$tmp_workspace/source/cli.json" "$tmp_workspace/config/opencode/cli.json"
ln -s "$tmp_workspace/source/AGENTS.md" "$tmp_workspace/config/opencode/AGENTS.md"
cp "$tmp_source_dir/safety-net/policy.json" "$tmp_workspace/source/safety-policy.json"
ln -s "$tmp_workspace/source/safety-policy.json" "$tmp_workspace/safety-home/policy.json"

# Never read/write live Safety Net policy or audit state during the trial.
for tmp_name in "${!CC_SAFETY_NET_@}"; do unset "$tmp_name"; done
export CC_SAFETY_NET_HOME="$tmp_workspace/safety-home"
export CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1
export BUN_INSTALL_CACHE_DIR="$tmp_workspace/bun-cache"
export npm_config_cache="$tmp_workspace/npm-cache"
export npm_config_update_notifier=false

export XDG_CONFIG_HOME="$tmp_workspace/config"
export XDG_DATA_HOME="$tmp_workspace/data"
export XDG_CACHE_HOME="$tmp_workspace/cache"
export XDG_STATE_HOME="$tmp_workspace/state"
export TMPDIR="$tmp_workspace/runtime"
unset OPENCODE_CONFIG OPENCODE_CONFIG_CONTENT OPENCODE_CLI_CONFIG_CONTENT OPENCODE_TUI_CONFIG OPENCODE_CONFIG_DIR
export SMOKESCREEN_BRAIN_DIR="${SMOKESCREEN_BRAIN_DIR:-$HOME/projects/smokescreen-artificial-brain}"
cd "$tmp_workspace/work"

opencode serve --hostname 127.0.0.1 --port 0 > "$tmp_workspace/server.log" 2>&1 &
tmp_pid=$!
trap 'kill "$tmp_pid" 2>/dev/null || true; wait "$tmp_pid" 2>/dev/null || true' EXIT
for tmp_attempt in {1..100}; do
  if grep -q '^server password ' "$tmp_workspace/server.log"; then break; fi
  sleep 0.1
done
tmp_url=$(grep -oE 'http://127\.0\.0\.1:[0-9]+' "$tmp_workspace/server.log" | head -1)
tmp_password=$(grep '^server password ' "$tmp_workspace/server.log" | cut -d' ' -f3)
test -n "$tmp_url" && test -n "$tmp_password"
export OPENCODE_PASSWORD="$tmp_password"

# Use OpenCode's own JSONC reader; no parser dependency or comment-stripping code.
opencode api --server "$tmp_url" location.get > "$tmp_workspace/location.json"
opencode api --server "$tmp_url" config.get > "$tmp_workspace/config-sources.json"
jq -e '[.[] | select(.type == "document" and ((.path // "") | endswith("opencode.jsonc"))) | .info] | last' \
  "$tmp_workspace/config-sources.json" > "$tmp_workspace/native-config.json"
jq -e '(.plugins | length == 2) and any(.plugins[]; . == "cc-safety-net@2.8.1")' \
  "$tmp_workspace/native-config.json" > /dev/null
# DonSeTch is the only web research interface; native search is not advertised.
jq -e '.websearch == false' "$tmp_workspace/native-config.json" > /dev/null
# Keep shell policy as one default allow plus exceptions, not another allowlist.
jq -e '[.permissions[] | select(.action == "shell" and .effect == "allow")] ==
  [{"action": "shell", "effect": "allow", "resource": "*"}]' \
  "$tmp_workspace/native-config.json" > /dev/null
# A configured but unloaded guard protects nothing. Wait for actual V2 activation.
for tmp_attempt in {1..120}; do
  opencode api --server "$tmp_url" plugin.list > "$tmp_workspace/plugins.json"
  if jq -e 'any(.data[]; .id == "cc-safety-net" and .state.status == "active")' \
      "$tmp_workspace/plugins.json" > /dev/null; then break; fi
  sleep 0.25
done
jq -e 'any(.data[]; .id == "cc-safety-net" and .state.status == "active")' \
  "$tmp_workspace/plugins.json" > /dev/null
tmp_adapter_dir=$(jq -er --arg home "$HOME" '.plugins[0] | if type == "object" then .package else . end | split("{env:HOME}") | join($home)' \
  "$tmp_workspace/native-config.json")

# Native profiles may contain earlier allow rules. Verify their effective final
# decisions; CC Safety Net supplies an independent pre-execution veto.
opencode api --server "$tmp_url" mcp.list > "$tmp_workspace/mcp.json"
for tmp_attempt in {1..40}; do
  opencode api --server "$tmp_url" agent.list > "$tmp_workspace/agents.json"
  if jq -e --arg home "$HOME" -f "$tmp_source_dir/permissions-check.jq" \
      "$tmp_workspace/agents.json" > /dev/null; then break; fi
  sleep 0.1
done
jq -e --arg home "$HOME" -f "$tmp_source_dir/permissions-check.jq" "$tmp_workspace/agents.json" > /dev/null
opencode api --server "$tmp_url" skill.list > "$tmp_workspace/skills.json"
opencode api --server "$tmp_url" mcp.list > "$tmp_workspace/mcp.json"
jq -e '(["add-knowledge-entry", "curate-lessons", "finish-work", "generate-release-notes", "review-pr", "start-work"] - [.data[].id] | length) == 0' \
  "$tmp_workspace/skills.json" > /dev/null
jq -e 'any(.data[]; .name == "donsetch" and .status.status == "connected")' "$tmp_workspace/mcp.json" > /dev/null

# Exercise the exact package OpenCode loaded, not a second version downloaded by a
# separate test installer. The fixtures invoke its V2 callbacks without executing
# sample commands. This is hook coverage, not end-to-end agent/model tool execution.
tmp_safety_package=
while IFS= read -r tmp_manifest; do
  if jq -e '.name == "cc-safety-net" and .version == "2.8.1"' "$tmp_manifest" > /dev/null; then
    tmp_safety_package=${tmp_manifest%/*}
    break
  fi
done < <(find "$tmp_workspace" -type f -name package.json -path '*cc-safety-net*')
test -n "$tmp_safety_package"
node "$tmp_source_dir/safety-check.mjs" "$tmp_safety_package" "$tmp_adapter_dir" "$tmp_workspace" "$tmp_scratch_root"

# The separate brain adapter retains its existing shared-role allowlist guard.
npm test --prefix "$tmp_adapter_dir"
printf 'PASS: native policy, active CC Safety Net 2.8.1, V2 hook fixtures, six skills, and DonSeTch MCP.\n'
printf 'No Nix, activation, inference, or sample-command execution was used.\n'
