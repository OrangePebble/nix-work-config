# The best way to set permission grants in Copilot CLI can only be made by root and
#  can't be a symlink, so they have to be done manually. Use the following:
/*
  sudo install -d -o root -g root -m 0755 /etc/github-copilot &&
  sudo install -T -o root -g root -m 0644 modules/copilot/managed-settings.json /etc/github-copilot/managed-settings.json
*/
{
  config,
  funcs,
  lib,
  pkgs,
  ...
}:
{
  home.sessionVariables = {
    COPILOT_HOME = "${config.xdg.configHome}/copilot";
    COPILOT_AUTO_UPDATE = "false"; # Unlike settings.autoUpdate, this also skips previously downloaded CLI builds.
    CC_SAFETY_NET_HOME = "${config.xdg.configHome}/cc-safety-net";
    CC_SAFETY_NET_PROJECT_TIGHTEN_ONLY = "1";
    SMOKESCREEN_BRAIN_DIR = "${config.home.homeDirectory}/projects/smokescreen-artificial-brain";
  };

  xdg.configFile = {
    "cc-safety-net/policy.json".source = funcs.mkMutableConfigSymlink ./safety-net.json;
    "copilot/settings.json" = {
      source = funcs.mkMutableConfigSymlink ./settings.json;
      # Copilot CLI replaces the file on setting changes instead of writing to it,
      #  which makes rebuilding try to create backup files but fail because the backup
      #  already exists. So we set this to forcefully overwrite.
      force = true;
    };
    "copilot/copilot-instructions.md".source = funcs.mkMutableConfigSymlink ./copilot-instructions.md;
    "copilot/mcp-config.json".source = funcs.mkMutableConfigSymlink ./mcp-config.json;
    "copilot/skills".source = funcs.mkMutableConfigSymlink ./skills;
  };

  systemd.user.tmpfiles.rules = [ "d /tmp/ai 0700 - - -" ];
  # Directory consent is separate from the manually deployed managed policy.
  home.shellAliases.copilot = "command copilot ${
    lib.escapeShellArgs [
      "--add-dir"
      "/tmp/ai"
      "--add-dir"
      "${config.home.homeDirectory}/simulation_outputs"
    ]
  }";

  home.packages = [
    pkgs.github-copilot-cli
    pkgs.jq
    pkgs.qsv
    pkgs.uv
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
