# Test ordered rules against concrete resources. Match OpenCode's Linux wildcard
# semantics, including the optional argument tail in patterns ending with " *".
# This is test code only; OpenCode remains the runtime permission evaluator.
def glob_regex:
  gsub("\\\\"; "/") | split("") | map(
    if . == "*" then ".*"
    elif . == "?" then "."
    elif IN(".", "+", "^", "$", "{", "}", "(", ")", "|", "[", "]") then "\\" + .
    else . end
  ) | join("") |
  if endswith(" .*") then .[0:-3] + "( .*)?" else . end |
  "^" + . + "$";

def glob_match($pattern):
  gsub("\\\\"; "/") | test($pattern | glob_regex; "p");

def decision($action; $resource):
  [.permissions[] | select(. as $rule |
    ($action | glob_match($rule.action)) and
    ($resource | glob_match($rule.resource)))] | last | .effect // "ask";

def common_probes:
  [
    ["read", "/project/.env", "deny"],
    ["read", "/project/service.env.production", "deny"],
    ["read", "/project/.env.example", "allow"],
    ["edit", "/project/.env.example", "deny"],
    ["read", ($home + "/.ssh/id_ed25519"), "deny"],
    ["read", ($home + "/.ssh/sample.env.example"), "deny"],
    ["edit", "/project/Cargo.lock", "deny"],
    ["edit", "/project/package-lock.json", "deny"],
    ["edit", "/project/pnpm-lock.yaml", "deny"],
    ["webfetch", "https://example.com/", "deny"],
    ["websearch", "example query", "deny"],
    ["shell", "*", "allow"],
    ["shell", "previously-unlisted-tool --check fixture", "allow"],
    ["shell", "python3 check_fixture.py", "allow"],
    ["shell", "npm test", "allow"],
    ["shell", "jq -n env", "allow"],
    ["shell", "touch /project/source", "allow"],
    ["shell", "git reset --hard", "allow"], # CC Safety Net supplies the veto, not this layer.
    ["shell", "pwd", "allow"],
    ["shell", "cat source.txt", "allow"],
    ["shell", "head -n 10 source.txt", "allow"],
    ["shell", "ls -la", "allow"],
    ["shell", "find . -name fixture", "allow"],
    ["shell", "rg TODO src", "allow"],
    ["shell", "git diff --stat", "allow"],
    ["shell", "git log --oneline -10", "allow"],
    ["shell", "qsv headers data.csv", "allow"],
    ["shell", "qsv select 1 data.csv", "allow"],
    ["shell", "nixfmt --check source.nix", "allow"],
    ["shell", "git push origin main", "ask"],
    ["shell", "timeout 5 git push origin main", "ask"],
    ["shell", "git -C /project push origin main", "ask"],
    ["shell", "git commit -m fixture", "ask"],
    ["shell", "git -C /project status", "allow"],
    ["shell", "timeout 5 git status", "allow"],
    ["shell", "rm source.txt", "ask"],
    ["shell", "timeout 5 /bin/rm source.txt", "ask"],
    ["shell", "mv old new", "ask"],
    ["shell", "cp source destination", "ask"],
    ["shell", "printf fixture | tee Cargo.lock", "ask"],
    ["shell", "sudo whoami", "ask"],
    ["shell", "doas whoami", "ask"],
    ["shell", "opencode plugin remove cc-safety-net", "ask"],
    ["shell", "whoami", "allow"],
    ["shell", "git branch --show-current", "allow"],
    ["shell", "nix --version", "allow"],
    ["shell", "mktemp -p /tmp/ai", "allow"],
    ["shell", "mktemp -d -p /tmp/ai", "allow"],
    ["shell", "printenv", "deny"],
    ["shell", "printenv PATH", "ask"],
    ["shell", "env", "ask"],
    ["shell", "pwd > /project/package-lock.json", "ask"],
    ["shell", "whoami >> /project/source", "ask"],
    ["shell", "echo test > /project/package-lock.json", "ask"],
    ["shell", "cat /project/.env", "ask"],
    ["shell", "cat /project/service.env", "ask"],
    ["shell", "cat source.txt < /project/secret", "ask"],
    ["shell", "echo `arbitrary-command`", "ask"],
    ["shell", "git log --ext-diff", "ask"],
    ["shell", "git show --ext-diff", "ask"],
    ["shell", "sort -o /project/source input", "ask"],
    ["shell", "cat $SECRET_FILE", "ask"],
    ["shell", "timeout 5 rm /project/source", "ask"],
    ["shell", "xargs rm", "ask"],
    ["shell", "xargs grep -l foo", "allow"],
    ["shell", "sudo cat /project/.env", "ask"],
    ["shell", "env FLAG=1 rm /project/source", "ask"],
    ["shell", "bash -c 'rm /project/source'", "ask"],
    ["shell", "eval 'rm /project/source'", "ask"],
    ["shell", "find . -exec rm {} +", "ask"],
    ["shell", "find /tmp/ai -mindepth 1 -name fixture -delete", "ask"],
    ["shell", "rg --pre=arbitrary-command pattern", "ask"],
    ["shell", "fd -x arbitrary-command", "ask"],
    ["shell", "fd --exec arbitrary-command", "ask"],
    ["shell", "fd -X arbitrary-command", "ask"],
    ["shell", "git -C /project ls-remote --upload-pack=arbitrary-command origin", "ask"],
    ["shell", "clangd --check=/project/source --query-driver=arbitrary-command", "ask"],
    ["shell", "git status", "allow"],
    ["shell", "git diff --output=/project/source", "ask"],
    ["shell", "git -C /project -c core.pager=arbitrary-command branch", "ask"],
    ["shell", "tar -tf file --checkpoint-action=exec=arbitrary-command", "ask"],
    ["shell", "qsv select 1 file.csv --output=/project/source", "ask"],
    ["shell", "jq --rawfile secret /project/.env .", "ask"],
    ["shell", "bazel query //...", "allow"],
    ["shell", "clangd --check=/project/source --compile-commands-dir=/project", "allow"],
    ["shell", "tmp_x=x arbitrary-command", "allow"],
    ["shell", "git clone https://example.invalid/repo /tmp/ai/../outside", "allow"],
    ["shell", "mktemp -p /tmp/ai > /project/source", "ask"],
    ["grep", "secret", "allow"],
    ["external_directory", "/etc/hosts", "ask"],
    ["external_directory", "/nix/store/package", "ask"],
    ["external_directory", ($home + "/projects/other"), "ask"],
    ["external_directory", ($home + "/simulation_outputs/run"), "allow"]
  ];

any(.data[]; .id == "build") and
any(.data[]; .id == "smokescreen-dev" and .mode == "primary") and
all(.data[];
  . as $agent |
  all(common_probes[]; . as $probe |
    ($agent | decision($probe[0]; $probe[1])) == $probe[2])) and
all(.data[] | select(.id == "build");
  decision("read"; "/project/source") == "allow" and
  decision("glob"; "*.ts") == "allow" and
  decision("donsetch_web_fetch"; "*") == "allow" and
  decision("donsetch_web_search"; "*") == "allow" and
  decision("donsetch_web_crawl"; "*") == "allow" and
  decision("donsetch_web_screenshot"; "*") == "allow" and
  decision("edit"; "/tmp/ai/fixture") == "allow" and
  decision("edit"; "/tmp/ai-other/fixture") == "ask" and
  decision("edit"; "/dev/null") == "allow" and
  decision("edit"; "/project/source") == "ask" and
  decision("external_directory"; "/tmp/ai/fixture") == "allow" and
  decision("external_directory"; "/tmp/ai-other/fixture") == "ask") and
all(.data[] | select(.id == "smokescreen-dev");
  decision("sw_dev_create_pull_request"; "*") == "ask")
