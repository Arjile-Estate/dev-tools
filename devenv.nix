{ pkgs, ... }:

{
  languages.go.enable = true;

  packages = with pkgs; [
    claude-code
    codex
    docker-client
    golangci-lint
  ];

  scripts.dev-tools.exec = ''
    exec go run . "$@"
  '';

  # Build the dev-tools binary as a Nix package:
  #   devenv build outputs.dev-tools
  outputs.dev-tools = pkgs.callPackage ./nix/package.nix { };

  enterTest = ''
    dev-tools test
  '';
}
