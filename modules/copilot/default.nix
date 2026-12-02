{
  config,
  funcs,
  lib,
  pkgs,
  ...
}:
{
  home.sessionVariables = {
    COPILOT_HOME = lib.mkDefault "${config.xdg.configHome}/copilot";
    COPILOT_AUTO_UPDATE = lib.mkDefault "false"; # Unlike settings.autoUpdate, this also skips previously downloaded CLI builds.
    COPILOT_EXP_COPILOT_CLI_SESSION_DEFAULT_MODEL_OVERRIDE = lib.mkDefault "control"; # Keep the saved model default; opt out of the startup model experiment.
    CC_SAFETY_NET_HOME = lib.mkDefault "${config.xdg.configHome}/cc-safety-net";
    CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY = lib.mkDefault "1";
    SMOKESCREEN_BRAIN_DIR = lib.mkDefault "${config.home.homeDirectory}/projects/smokescreen-artificial-brain";
  };

  xdg.configFile = {
    "cc-safety-net/policy.json".source = funcs.mkMutableConfigSymlink ./safety-net.json;
    "copilot/settings.json".source = funcs.mkMutableConfigSymlink ./settings.json;
    "copilot/copilot-instructions.md".source = funcs.mkMutableConfigSymlink ./copilot-instructions.md;
    "copilot/mcp-config.json".source = funcs.mkMutableConfigSymlink ./mcp-config.json;
  };

  home.packages = [
    pkgs.github-copilot-cli
    pkgs.jq
    pkgs.qsv
    (pkgs.stdenvNoCC.mkDerivation rec {
      pname = "cc-safety-net";
      version = "2.8.1";

      src = pkgs.fetchurl {
        url = "https://registry.npmjs.org/cc-safety-net/-/cc-safety-net-${version}.tgz";
        hash = "sha256-V1DRm0FdmUnWZZ+aOg01UJxGYaymNJa5eQeyO9u2xXg=";
      };

      nativeBuildInputs = [ pkgs.makeWrapper ];
      dontBuild = true;

      # The published CLI and engine are bundled; the pre-execution hook needs no npm
      # install, package download, or mutable node_modules at tool-execution time.
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/lib/cc-safety-net" "$out/bin"
        cp -R dist package.json LICENSE "$out/lib/cc-safety-net/"
        makeWrapper ${pkgs.nodejs}/bin/node "$out/bin/cc-safety-net" \
          --add-flags "$out/lib/cc-safety-net/dist/bin/cc-safety-net.js"
        ln -s cc-safety-net "$out/bin/ccsn"
        runHook postInstall
      '';

      meta = {
        description = "Deterministic pre-execution guard for coding agents";
        homepage = "https://ccsafetynet.com";
        license = pkgs.lib.licenses.mit;
        mainProgram = "cc-safety-net";
      };
    })
  ];

}
