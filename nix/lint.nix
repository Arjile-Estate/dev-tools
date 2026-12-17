# Lint check for dev-tools.
#
# Runs golangci-lint and a read-only formatting check on the same Go source
# and dependencies as the package. The result only depends on that source, so
# a result served from the binary cache means lint already passed on it.
{
  dev-tools,
  golangci-lint,
}:

dev-tools.overrideAttrs (previousAttrs: {
  name = "dev-tools-lint-${previousAttrs.version}";

  # Reuse the Go dependencies already downloaded for the package.
  inherit (dev-tools) goModules;

  nativeBuildInputs = (previousAttrs.nativeBuildInputs or [ ]) ++ [ golangci-lint ];

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR"
    export GOLANGCI_LINT_CACHE="$TMPDIR/golangci-lint-cache"

    echo "Running golangci-lint"
    golangci-lint run

    echo "Checking formatting"
    unformatted_files="$(gofmt -l main.go cmd internal)"
    if [ -n "$unformatted_files" ]; then
      echo "These files are not formatted. Run 'dev-tools lint' to fix them:" >&2
      echo "$unformatted_files" >&2
      exit 1
    fi

    runHook postBuild
  '';

  # The package build runs the tests; this check only lints.
  doCheck = false;

  installPhase = ''
    runHook preInstall
    echo "lint passed" > "$out"
    runHook postInstall
  '';

  dontFixup = true;
})
