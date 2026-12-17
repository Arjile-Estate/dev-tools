{
  description = "dev-tools: unified development command runner";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      # Use from another flake with `inputs.dev-tools.overlays.default`
      # to get `pkgs.dev-tools`.
      overlays.default = final: prev: {
        dev-tools = final.callPackage ./nix/package.nix { };
      };

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          dev-tools = pkgs.callPackage ./nix/package.nix { };
          default = self.packages.${system}.dev-tools;
        }
      );

      # The package build runs the Go test suite and the lint check runs the
      # linters. Both only depend on the Go source, so a result served from
      # the binary cache means they already passed on that exact source,
      # whatever the commit. Run with `nix flake check`.
      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          dev-tools = self.packages.${system}.dev-tools;
          lint = pkgs.callPackage ./nix/lint.nix {
            dev-tools = self.packages.${system}.dev-tools;
          };
        }
      );
    };
}
