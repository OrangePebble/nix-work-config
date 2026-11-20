// Test the installed, pinned plugin's real V2 pre-execution callbacks with a
// minimal SDK context. No sample command or native file tool is executed.
// check.sh separately verifies activation inside the real OpenCode server.
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { test } from "node:test";

const [, , packageDir, adapterDir, workspace, scratchRoot] = process.argv;
assert(
  packageDir && adapterDir && workspace && scratchRoot,
  "Run through check.sh",
);
assert.equal(
  dirname(resolve(workspace)),
  resolve(scratchRoot),
  "Fixtures must stay in the check's scratch root",
);
assert.equal(process.env.CC_SAFETY_NET_HOME, join(workspace, "safety-home"));
assert.equal(process.env.CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY, "1");
const manifest = JSON.parse(
  readFileSync(join(packageDir, "package.json"), "utf8"),
);
assert.equal(manifest.name, "cc-safety-net");
assert.equal(manifest.version, "2.8.1");
const policy = JSON.parse(
  readFileSync(join(process.env.CC_SAFETY_NET_HOME, "policy.json"), "utf8"),
);
assert.equal(policy.safety.level, "strict");

// Effect is already a dev dependency of the separate brain adapter; no new
// runtime helper or project dependency is introduced for these tests.
const { Effect } = await import(
  pathToFileURL(join(adapterDir, "node_modules/effect/dist/index.js"))
);
const { default: plugin } = await import(
  pathToFileURL(join(packageDir, "dist/index.js"))
);
const root = join(workspace, "safety-fixtures");
mkdirSync(join(root, ".cc-safety-net"), { recursive: true });
for (const name of [
  ".env",
  "service.env",
  ".env.example",
  "source.txt",
  "Cargo.lock",
  "package-lock.json",
  "key.key",
]) {
  writeFileSync(join(root, name), "SYNTHETIC TEST DATA\n");
}
// Deliberate weakening: the user policy must remain Strict with tighten-only set.
writeFileSync(
  join(root, ".cc-safety-net/policy.json"),
  JSON.stringify({ version: 1, safety: { level: "standard" } }),
);
const hooks = new Map();
const hook = (scope) => (name, callback) =>
  Effect.sync(() => {
    hooks.set(`${scope}.${name}`, callback);
    return () => {};
  });
await Effect.runPromise(
  plugin.effect({
    options: { shell: "posix" },
    location: { directory: root },
    tool: { hook: hook("tool") },
    shell: { hook: hook("shell") },
    command: {
      list: () => Effect.succeed({ data: [{ name: "cc-safety-net" }] }),
    },
  }),
);
assert(hooks.has("tool.execute.before"));
assert(hooks.has("shell.create.before"));
const check = (tool, input) =>
  Effect.runPromise(
    hooks.get("tool.execute.before")({
      tool,
      input,
      sessionID: "safety-net-fixture",
      agent: "build",
      id: "fixture",
      messageID: "fixture",
    }),
  );
const shell = (command) => check("shell", { command, workdir: root });

for (const command of [
  "git status",
  "git diff --stat",
  "cat source.txt",
  "cat .env.example",
  "timeout 5 git status",
]) {
  test(`guard permits ordinary input: ${command}`, () => shell(command));
}
for (const command of [
  "cat .env",
  "cat key.key",
  "bash -c 'cat .env'",
  "env FLAG=1 bash -c 'cat .env'",
  "git reset --hard",
  "git push --force",
  "timeout 5 bash -c 'git reset --hard'",
  "bash -c 'git push --force'",
  "$(printf cat) source.txt",
]) {
  test(`guard blocks risky/uncertain input: ${command}`, () =>
    assert.rejects(shell(command), /BLOCKED by CC Safety Net/));
}
test("explicit secret read is blocked", () =>
  assert.rejects(
    check("read", { path: join(root, ".env") }),
    /BLOCKED by CC Safety Net/,
  ));
test("explicit secret content search is blocked", () =>
  assert.rejects(
    check("grep", { pattern: "TEST", path: join(root, ".env") }),
    /BLOCKED by CC Safety Net/,
  ));
test("template read is allowed", () =>
  check("read", { path: join(root, ".env.example") }));
test("policy edits are blocked", () =>
  assert.rejects(
    check("edit", {
      path: join(process.env.CC_SAFETY_NET_HOME, "policy.json"),
      oldText: "strict",
      newText: "standard",
    }),
    /BLOCKED by CC Safety Net/,
  ));

// Document gaps instead of mistaking an allow for a safety guarantee. Native
// approval rules cover these shell forms; file-tool lockfile edits remain denied.
for (const command of [
  "rm source.txt",
  "xargs rm",
  "timeout 5 rm source.txt",
  "git push origin main",
  "cat service.env",
  'cat "$TARGET"',
  "cat source.txt > Cargo.lock",
  "git diff --output=source.txt",
]) {
  test(`known limitation: guard alone permits ${command}`, () =>
    shell(command));
}
// Unlike the consent-gated gaps above, these also pass the native shell policy.
// This explicitly records the loss of whitelist/general secret/write containment.
for (const command of [
  "jq -n env",
  "touch source.txt",
  "xargs grep -l fixture",
]) {
  test(`allow-by-default consequence: guard permits ${command}`, () =>
    shell(command));
}
test("known limitation: lockfile edit passes this guard; native edit denial is needed", () =>
  check("edit", {
    path: join(root, "Cargo.lock"),
    oldText: "old",
    newText: "new",
  }));
test("known limitation: recursive grep is not filtered per result", () =>
  check("grep", { pattern: "TEST", path: root }));
