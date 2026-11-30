{
  config,
  funcs,
  lib,
  pkgs,
  ...
}:
let
  safetyNet = import ../cc-safety-net.nix { inherit pkgs; };
in
{
  home.packages = [
    pkgs.github-copilot-cli
    pkgs.jq
    pkgs.qsv
    safetyNet
  ];

  home.sessionVariables = {
    SMOKESCREEN_BRAIN_DIR = lib.mkDefault "${config.home.homeDirectory}/projects/smokescreen-artificial-brain";
    CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY = lib.mkDefault "1";
    # Unlike settings.autoUpdate, this also skips previously downloaded CLI builds.
    COPILOT_AUTO_UPDATE = lib.mkDefault "false";
  };

  # Reuse the exact same standard user policy as OpenCode. Defining the same
  # source in both modules also lets either module own the link independently.
  home.file = {
    ".cc-safety-net/policy.json".source =
      funcs.mkMutableConfigSymlink ../../opencode/opencode-config/safety-net/policy.json;
    ".copilot/settings.json".source = funcs.mkMutableConfigSymlink ./settings.json;
    ".copilot/copilot-instructions.md".source = funcs.mkMutableConfigSymlink ./copilot-instructions.md;
  };
  # config.json (auth/local state), permissions-config.json, mcp-config.json and
  # plugin registries stay app-owned. No generated settings, Copilot wrapper, or
  # all-permissions flag.
}
