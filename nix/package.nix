# Nix package for dev-tools.
#
# This file follows the nixpkgs `callPackage` convention so it can be used
# from the flake in the repository root, from an overlay, or copied into a
# nixpkgs checkout. Keep `version` in sync with the one in cmd/root.go and
# CHANGELOG.md when preparing a release.
{
  lib,
  buildGoModule,
}:

buildGoModule (finalAttrs: {
  pname = "dev-tools";
  version = "1.7.2";

  # Only the files that affect the Go build are part of the source, so that
  # edits to documentation, CI config or local state do not trigger a rebuild
  # or a new test run. Keep this list in step with the "Fingerprint the build
  # inputs" step in .github/workflows/nix.yml.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../go.mod
      ../go.sum
      ../main.go
      ../cmd
      ../internal
    ];
  };

  # Hash of the fetched Go module dependencies. Update it whenever go.mod or
  # go.sum change: set it to lib.fakeHash, run `nix build`, and copy the hash
  # from the error message.
  vendorHash = "sha256-BTqNxk+v6NCdUEBDVE7XjqCIkavs9qO48l/h80KeyRo=";

  env.CGO_ENABLED = 0;

  # Same flags as .goreleaser.yaml so the binary reports its version.
  ldflags = [
    "-s"
    "-w"
    "-X dev-tools/cmd.version=${finalAttrs.version}"
  ];

  meta = {
    description = "Unified development command runner driven by a .dev-config.yaml file";
    homepage = "https://github.com/Arjile-Estate/dev-tools";
    changelog = "https://github.com/Arjile-Estate/dev-tools/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "dev-tools";
    platforms = lib.platforms.unix;
  };
})
