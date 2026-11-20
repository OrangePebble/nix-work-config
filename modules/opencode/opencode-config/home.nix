{
  config,
  funcs,
  lib,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    opencode
    jq
    qsv
  ];

  home.sessionVariables = {
    SMOKESCREEN_BRAIN_DIR = lib.mkDefault "${config.home.homeDirectory}/projects/smokescreen-artificial-brain";
    # CC Safety Net has no policy-file equivalent for rejecting project weakenings.
    CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY = lib.mkDefault "1";
  };

  home.file.".cc-safety-net/policy.json".source =
    funcs.mkMutableConfigSymlink ./safety-net/policy.json;

  # Standard, editable OpenCode files; no generated settings or injected JSON layers.
  xdg.configFile = {
    "opencode/opencode.jsonc".source = funcs.mkMutableConfigSymlink ./opencode.jsonc;
    "opencode/cli.json".source = funcs.mkMutableConfigSymlink ./cli.json;
    "opencode/AGENTS.md".source = funcs.mkMutableConfigSymlink ./AGENTS.md;
  };
}
