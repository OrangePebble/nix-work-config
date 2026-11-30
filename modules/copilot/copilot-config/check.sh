#!/usr/bin/env bash
# Offline inspection and hook-only fixtures: no prompt, model, research or brain sync.
set -euo pipefail

tmp_source=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
tmp_brain=${SMOKESCREEN_BRAIN_DIR:-$HOME/projects/smokescreen-artificial-brain}
test -r "$tmp_brain/agents/smokescreen-dev.agent.md"
command -v copilot > /dev/null
command -v cc-safety-net > /dev/null
command -v node > /dev/null
command -v jq > /dev/null

tmp_root=${TMPDIR:-/tmp/ai}
mkdir -m 700 -p "$tmp_root"
tmp_root=$(cd -- "$tmp_root" && pwd)
tmp_workspace=$(mktemp -d -p "$tmp_root")
printf 'Isolated Copilot test workspace: %s\n' "$tmp_workspace"
mkdir -p "$tmp_workspace/source" "$tmp_workspace/home/.copilot" "$tmp_workspace/home/projects" \
  "$tmp_workspace/runtime" "$tmp_workspace/work" "$tmp_workspace/safety"
for tmp_file in settings.json copilot-instructions.md; do
  cp "$tmp_source/$tmp_file" "$tmp_workspace/source/$tmp_file"
  ln -s "$tmp_workspace/source/$tmp_file" "$tmp_workspace/home/.copilot/$tmp_file"
done
ln -s "$tmp_brain" "$tmp_workspace/home/projects/smokescreen-artificial-brain"
cp "$tmp_source/../../opencode/opencode-config/safety-net/policy.json" "$tmp_workspace/safety/policy.json"

# Isolate configuration, credentials, caches and audit logs. The offline switch
# prevents even incidental Copilot authentication, telemetry and update requests.
for tmp_name in "${!CC_SAFETY_NET_@}"; do unset "$tmp_name"; done
unset COPILOT_GITHUB_TOKEN GH_TOKEN GITHUB_TOKEN COPILOT_CUSTOM_INSTRUCTIONS_DIRS
unset COPILOT_ALLOW_ALL COPILOT_ASSISTED_APPROVAL
export HOME="$tmp_workspace/home" COPILOT_HOME="$tmp_workspace/home/.copilot"
export XDG_CONFIG_HOME="$tmp_workspace/config" XDG_DATA_HOME="$tmp_workspace/data"
export XDG_CACHE_HOME="$tmp_workspace/cache" XDG_STATE_HOME="$tmp_workspace/state"
export TMPDIR="$tmp_workspace/runtime" SMOKESCREEN_BRAIN_DIR="$tmp_brain"
export COPILOT_OFFLINE=true COPILOT_AUTO_UPDATE=false
export CC_SAFETY_NET_HOME="$tmp_workspace/safety" CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY=1
cd "$tmp_workspace/work"

copilot --no-auto-update config --list --json > "$tmp_workspace/settings.json"
jq -e '.model == "gpt-6-luna" and .defaultPermissionMode == "manual" and
  .contextTier == "default" and .planContextTier == "default" and
  .footer.showContextWindow == true and
  .autoUpdate == false and .remoteSessions == false and .remoteExport == false and
  (has("permissions") | not)' "$tmp_workspace/settings.json" > /dev/null
copilot --no-auto-update plugin list --json > "$tmp_workspace/plugins.json"
jq -e 'any(.[]; .name == "smokescreen-artificial-brain" and .enabled and .source == "live")' \
  "$tmp_workspace/plugins.json" > /dev/null
copilot --no-auto-update skill list --json > "$tmp_workspace/skills.json"
jq -e '(["add-knowledge-entry", "curate-lessons", "finish-work", "generate-release-notes", "review-pr", "start-work"] -
  [.[] | select(.source == "plugin" and .enabled) | .name] | length) == 0' \
  "$tmp_workspace/skills.json" > /dev/null
copilot --no-auto-update instruction list --json > "$tmp_workspace/instructions.json"
jq -e 'any(.[]; .id == "home-copilot" and .defaultDisabled == false)' \
  "$tmp_workspace/instructions.json" > /dev/null
copilot --no-auto-update mcp list --json > "$tmp_workspace/mcp.json"
jq -e '.mcpServers | has("donsetch") | not' "$tmp_workspace/mcp.json" > /dev/null
cc-safety-net --version | grep -Eq '(^| )v?2\.8\.1$'
node "$tmp_source/check-native.mjs" "$(command -v copilot)" "$tmp_workspace"
printf 'PASS: native context/UI settings, live brain plugin, six skills, instructions, no DonSeTch MCP, and Safety Net hook.\n'
printf 'No live config, remembered approvals, authentication, sessions or services were changed.\n'
