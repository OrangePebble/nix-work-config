{
  pkgs,
  opts,
  vars,
  ...
}:
{
  nixpkgs.config = {
    allowUnfree = true;
    allowUnfreePredicate = _: true;
  };
  home.packages = with pkgs; [
    github-copilot-cli
  ];
}
