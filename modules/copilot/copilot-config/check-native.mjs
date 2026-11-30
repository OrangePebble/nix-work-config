// Validation only. This file is not a Copilot plugin or runtime permission hook.
import assert from "node:assert/strict";
import {
  existsSync,
  mkdirSync,
  readFileSync,
  realpathSync,
  writeFileSync,
} from "node:fs";
import { createRequire } from "node:module";
import { dirname, join, resolve } from "node:path";
import { spawnSync } from "node:child_process";
import { test } from "node:test";

const [, , executable, workspace] = process.argv;
assert(executable && workspace, "Run through check.sh");
assert.equal(process.env.HOME, join(workspace, "home"));
assert.equal(process.env.TMPDIR, join(workspace, "runtime"));
assert.equal(process.env.COPILOT_OFFLINE, "true");
const settings = JSON.parse(
  readFileSync(join(workspace, "settings.json"), "utf8"),
);
const entryDir = dirname(realpathSync(executable));
const candidates = [
  entryDir,
  resolve(entryDir, "../lib/github-copilot-cli"),
].map((root) =>
  join(
    root,
    "prebuilds",
    `${process.platform}-${process.arch}`,
    "runtime.node",
  ),
);
const nativePath = candidates.find(existsSync);
assert(
  nativePath,
  "Native-schema check needs the packaged JS CLI (tested with Copilot 1.0.98)",
);
const native = createRequire(import.meta.url)(nativePath);

for (const [key, value] of Object.entries(settings)) {
  test(`Copilot's own schema accepts ${key}`, () => {
    const result = native.userSettingsValidateTopKeyValue(
      key,
      value,
      false,
      process.env,
    );
    assert(result.ok, JSON.stringify(result));
  });
}
const resources = await native.hookLoadResources({
  cwd: join(workspace, "work"),
  repoRoot: join(workspace, "work"),
  settingsJson: JSON.stringify(settings),
  userHooksDir: join(process.env.COPILOT_HOME, "hooks"),
  discoverPolicies: false,
});
test("Copilot discovers the enabled upstream preToolUse hook", () => {
  assert.equal(resources.length, 1);
  assert.equal(resources[0].event, "preToolUse");
  assert.equal(resources[0].enabled, true);
  assert.equal(
    settings.hooks.preToolUse[0].bash,
    "cc-safety-net hook --copilot-cli",
  );
});

// Exercise the real packaged upstream Copilot hook, never the sample commands.
// A passing guard emits nothing: native approval and remembered rules still decide.
const fixtures = join(workspace, "fixtures");
mkdirSync(fixtures);
for (const name of [
  ".env",
  "service.env",
  ".env.example",
  "key.key",
  "source.txt",
  "Cargo.lock",
]) {
  writeFileSync(join(fixtures, name), "SYNTHETIC TEST DATA\n");
}
function hook(toolName, toolArgs) {
  const child = spawnSync("cc-safety-net", ["hook", "--copilot-cli"], {
    input: JSON.stringify({ cwd: fixtures, toolName, toolArgs }),
    encoding: "utf8",
    timeout: 15000,
  });
  assert.equal(child.status, 0, child.stderr || String(child.error));
  return child.stdout.trim() ? JSON.parse(child.stdout) : {};
}
for (const command of [
  "git status",
  "git diff --stat",
  "timeout 5 git status",
  "cat source.txt",
  "cat .env.example",
]) {
  test(`guard leaves native approvals in control: ${command}`, () => {
    assert.equal(hook("bash", { command }).permissionDecision, undefined);
  });
}
for (const command of [
  "git reset --hard",
  "git push --force",
  "bash -c 'git reset --hard'",
  "cat .env",
  "cat key.key",
]) {
  test(`upstream guard blocks: ${command}`, () => {
    assert.equal(hook("bash", { command }).permissionDecision, "deny");
  });
}
test("upstream guard blocks an explicit secret file view", () => {
  assert.equal(
    hook("view", { path: join(fixtures, ".env") }).permissionDecision,
    "deny",
  );
});
// Record non-parity rather than promising OpenCode's per-file denials or shell asks.
for (const command of [
  "rm source.txt",
  "git push origin main",
  "cat service.env",
  "cat source.txt > Cargo.lock",
]) {
  test(`known limitation: only native permissions can prompt for ${command}`, () => {
    assert.equal(hook("bash", { command }).permissionDecision, undefined);
  });
}
test("lockfile edits are not specially blocked by this guard", () => {
  assert.equal(
    hook("edit", { path: join(fixtures, "Cargo.lock") }).permissionDecision,
    undefined,
  );
});
