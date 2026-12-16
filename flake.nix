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
      packageArgs = {
        buildRevision = self.rev or (self.dirtyRev or "");
      };
    in
    {
      # Use from another flake with `inputs.dev-tools.overlays.default`
      # to get `pkgs.dev-tools`.
      overlays.default = final: prev: {
        dev-tools = final.callPackage ./nix/package.nix packageArgs;
      };

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          dev-tools = pkgs.callPackage ./nix/package.nix packageArgs;
          default = self.packages.${system}.dev-tools;
        }
      );
    };
}
