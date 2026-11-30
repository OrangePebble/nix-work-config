{ pkgs }:
pkgs.stdenvNoCC.mkDerivation rec {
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
}
