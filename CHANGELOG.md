# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- Building from source now requires Go 1.27 or higher: `go.mod` declares the Go release pinned by the Nix toolchain, which is the one CI tests with, and release binaries are built with it.
- The Nix workflow is the only test and lint CI. The separate `Test` (Go 1.22 and 1.23) and `Lint` GitHub workflows are removed.
- Nix CI on pull requests no longer installs Nix when the test and lint results for the build inputs are already known and still in the shared cache, signed by the project's cache key.
- Nix CI on pull requests fetches already known test and lint results straight from the shared cache, without downloading nixpkgs, when the build inputs are unchanged. Pushes to `main` always run the full build.
- Nix CI no longer installs devenv to run lint: lint is a flake check (`nix/lint.nix`, run by `nix flake check`) built and published with the package, so a result served from the shared cache skips lint that passed on the same Go source. `dev-tools cache:push` publishes the lint result too.
- Nix CI no longer runs `devenv test`: the Nix package build already runs the Go test suite, so a package served from the shared cache skips tests that passed on the same Go source, even on a different commit. The package is also exposed as a flake check (`nix flake check`).

### Fixed
- `dev-tools validate`, `status`, `onboard` and the help text no longer garble a path, status or command name that contains a `%` sign.

### Added
- Shared signed Cachix builds for Nix CI and developers, and GitHub build attestations for release archives.
- Linux and macOS CI for devenv tests, lint, and the Nix package build alongside the existing Go workflows.
- Nix packaging: `nix/package.nix` builds the binary with `buildGoModule`, exposed through `flake.nix` (`nix run`, `nix profile install`, `overlays.default`) and as `outputs.dev-tools` in `devenv.nix` (`devenv build outputs.dev-tools`).

## [1.7.2] - 2026-12-10

### Fixed
- A relative `services.compose.file` now resolves against the project directory given with `-p`, like `run:` steps and `.env`. Before, it resolved against the caller's cwd, so targets with a `services:` step failed (or used another checkout's compose file) when run with `-p` from elsewhere.

## [1.7.1] - 2026-11-26

### Fixed
- The test suite no longer fails in build sandboxes where `/` is writable (for example a single-user Nix build): the logging stdout-fallback test no longer assumes the filesystem root is read-only.

## [1.7.0] - 2026-11-06

### Added
- Opt-in DEV-RESULT v1 emits bounded validation summaries while retaining complete redacted stdout, stderr, and drill-down artifacts for later inspection with `dev-tools result`.
- Enabled validations receive isolated run IDs and directories, bounded retention, and an optional versioned diagnostics-adapter contract with resource limits and source-path confinement.
- DEV-RESULT diagnostics adapters are available for `build`, `typecheck`, `lint`, and `lint:dead-code`, not only `test` and `test:focused`.
- Diagnostics responses may carry optional `column`, `rule`, and `task` fields; results render them as `<task>: <message> (<file>:<line>:<column>) [<rule>]`. Older dev-tools releases reject responses that carry these fields.
- `diagnostics_adapter.required: true` reports `structured source <patterns> is missing` when the command wrote no structured evidence.
- DEV-RESULT text and JSON results mark whether diagnostics came from structured evidence or the rendered log (`diagnostics: structured` / `diagnostics: fallback (<reason>)`), and record the requested passthrough scope as `command.scope`.

### Changed
- The DEV-RESULT rendered-log fallback ignores pnpm and Turbo banners and totals, and reports package-manager failure echoes only when no other actionable line exists.
- At the 7-line minimum budget the text envelope drops the `diagnostics:` line instead of overflowing; the sidecar keeps it.
- Compact JSON output keeps evidence longer under its byte budget: it drops per-diagnostic detail fields and shortens messages before dropping a failure or warning, and omits drill-down commands for empty evidence.
- The rendered-log fallback also ignores Turbo 2 `command finished with error` echoes, keeps compiler code frames, and shows the first log line beside an echo when no line reads as a failure.
- Adapter fallback reasons come from typed adapter results instead of error-text matching, and fallbacks are logged to the activity log.

## [1.6.2] - 2026-07-10

### Fixed
- Re-running a daemon command whose daemon is already running (e.g. `dev-tools dev`) no longer fails with a cryptic `Command '<name>' failed with error code: 1`. The reason ("process already running") was previously written only to the log file, so the terminal gave no clue why. Starting a second copy of an already-running daemon is now an idempotent no-op that succeeds (exit 0) and prints a clear, actionable message — `✓ Daemon '<name>' is already running (PID N)` plus hints to `dev-tools restart <name>` / `dev-tools stop <name>`. The existing PID file is left untouched; genuinely stale PID files are still cleaned up and the daemon started as before.

## [1.6.1] - 2026-06-07

### Changed
- `--help` now states explicitly that global flags (`--format`, `--no-color`, `-p/--project-dir`, `-v/--verbose`, `-w/--watch`, `--version`) must be placed **before** the command name. Arguments after the command name are passed through to the command and are not interpreted by dev-tools, so e.g. `dev-tools validate -p ./svc` silently ignored `-p`; the correct form is `dev-tools -p ./svc validate`. No parsing behaviour changed — this is a documentation clarification.

## [1.6.0] - 2026-06-06

### Added
- `services.non_blocking` flag for command steps. When `true` and the Docker daemon is not running, the services dependency (compose + containers) is skipped with a warning and the command continues instead of failing. Defaults to `false` (unchanged behaviour). Daemon-availability is detected via `docker info`; if the daemon is running, a genuine compose/container failure still blocks as before.

## [1.5.2] - 2026-06-05

### Fixed
- Installer no longer reports a spurious failure on a successful install: the `EXIT` cleanup trap referenced a `main()`-local `tmp_dir` that was out of scope when the trap fired, tripping `set -u` (`tmp_dir: unbound variable`). `tmp_dir` is now a script global so cleanup runs cleanly.
- Installer resolves the latest release via the github.com `/releases/latest` redirect instead of the unauthenticated GitHub API, which is rate-limited to 60 req/hr per IP and returned 403 on token-less `curl | bash` installs. `GITHUB_TOKEN`/`GH_TOKEN` is now honoured when present.

## [1.5.0] - 2026-05-15

### Added
- Automatic JSON output when running inside a Claude Code session (detected via `CLAUDE_CODE=1` env var). Pass `--format text` to override.
- `--format json` support extended to all built-in commands that previously only emitted text: `logs`, `restart`, `stop`, `cleanup-pids`, `cleanup-all`, `validate`, and `version`.
- New `internal/commands/format.go` helper exposing `FormatCtxKey`, `FormatFromContext(cmd)`, and `EmitJSON(cmd, payload)` for consistent JSON output across handlers.
- `executor.CleanupSummary` struct returned alongside `ExecutionResult` from `CleanupStalePIDFiles` / `CleanupStalePIDFilesWithTermination`, providing structured cleaned-files/active-processes/errors arrays for JSON output.

### Changed
- `status` command no longer sniffs `--format=json` from `args`; the output format is now propagated through the cobra command context.
- `CleanupStalePIDFiles` and `CleanupStalePIDFilesWithTermination` now return `(ExecutionResult, CleanupSummary)` instead of just `ExecutionResult`.

## [1.2.0] - 2026-03-02

### Added
- User-defined commands in `.dev-config.yaml` now take precedence over built-in commands, allowing users to override commands like `logs` with their own definitions

## [1.1.1] - 2026-03-02

### Fixed
- Background daemon processes no longer leak stdout/stderr to the terminal; output is explicitly redirected to /dev/null

## [1.1.0] - 2026-03-02

### Fixed
- Daemon restart/stop from another terminal now properly terminates foreground daemon instances
- Process group signaling: foreground daemons now run in their own process group, allowing `stop` and `restart` to kill the entire process tree (shell + children)
- PID file race condition: restart no longer causes the old foreground instance to delete the new daemon's PID file
- Signal forwarding: Ctrl+C now propagates to the entire daemon process group instead of just the shell process

### Added
- `signalProcessGroup` helper for platform-specific process group signaling (Unix sends to group leader; Windows falls back to single-process signal)
- `RemovePIDFileIfOwned` function to prevent PID file ownership races during restart
- Termination feedback: foreground daemons now print a message when killed externally (e.g., "Daemon 'test-daemon' was terminated by signal: terminated")

## [1.0.0] - 2026-02-11

### Added
- MIT LICENSE file
- CHANGELOG.md following keepachangelog format
- `dev-tools schema` command to export JSON schema for `.dev-config.yaml`
- GitHub Actions CI/CD workflows (test, lint, release)
- GoReleaser configuration for cross-platform binary releases
- `install.sh` one-line installer script
- Build-time version injection via ldflags

### Changed
- Version bumped from 0.50.0 to 1.0.0
- Installation section in README updated with quick install via curl
- Version history moved from README to CHANGELOG.md

## [0.50.0]

### Added
- Closed all 50 tracked issues
- Comprehensive test coverage (73-96%)

## [0.40.0]

### Removed
- **BREAKING**: Removed deprecated `ExecuteCommandWithSteps` method (use `ExecuteCommandWithOptions`)
- **BREAKING**: Removed deprecated `start_services` configuration (use `services` configuration)
- **BREAKING**: Removed deprecated `StartDockerService` function (use `StartDockerServiceTyped`)
- **BREAKING**: Removed Docker Compose V1 (`docker-compose`) fallback support (use Docker Compose V2 built into Docker CLI)

### Changed
- Changed legacy daemon status marker from "(legacy)" to "(unknown)"
- Removed migration guide for `start_services` as it is no longer supported

## [0.35.0]

### Added
- JSON schema validation for `.dev-config.yaml` files
- `dev-tools validate` command for explicit configuration validation
- Automatic validation on config load with detailed error messages
- Schema enforces correct types, required fields, and patterns

## [0.34.0]

### Changed
- Extracted magic numbers to named constants
- Improved code maintainability and readability
- Better timeout and display width management

## [0.33.0]

### Changed
- Split monolithic `built_in.go` into focused modules
- Separated commands: logs, cleanup, daemon, status, onboard
- Improved single-responsibility principle adherence

## [0.32.0]

### Added
- Implemented zerolog for high-performance structured logging
- JSON-formatted logs for easy parsing and analysis
- Context-rich log entries with timestamps and metadata
- Zero-allocation JSON encoding for minimal overhead

## [0.31.0]

### Changed
- Standardized error handling patterns across codebase
- Custom error types for better error context
- Improved error messages and debugging information
- Replaced `os.Exit()` with proper error returns

## [0.23.0]

### Added
- File watch mode with automatic command re-execution
- Debouncing to prevent rapid re-runs
- Glob pattern support for file matching
- `context.Context` support for command cancellation
- Graceful shutdown and cleanup on interrupts

## [0.22.0]

### Changed
- Eliminated shell injection vulnerabilities
- Implemented POSIX shell argument escaping
- Thread-safe color output with atomic operations
- Secure command execution without shell interpolation

## [0.21.0]

### Changed
- Split `executor_shell.go` into focused modules
- Extracted helper functions for better modularity
- Improved test coverage and code organization

## [0.20.0]

### Changed
- Replaced `map[string]interface{}` with typed Docker config structs
- Type-safe configuration handling
- Better IDE support and compile-time checking

## [0.19.0]

### Added
- Configurable retry logic for transient failures
- Retry delays with configurable time units
- Selective retry based on exit codes

## [0.16.0]

### Added
- Support for Java/Maven, .NET, PHP, and Ruby projects
- JSON output format for `status` command (`--format json`)
- Machine-readable output for automation and monitoring
- Enhanced status command with comprehensive system information

## [0.15.0]

### Added
- Onboard command for AI assistant documentation

## [0.14.0]

### Added
- Shell completion for Bash, Zsh, and Fish

## [0.13.0]

### Added
- Docker Compose integration

## [0.12.0]

### Added
- Enhanced service management with health checks

## [0.11.0]

### Added
- Daemon process management with PID tracking

[Unreleased]: https://github.com/Arjile-Estate/dev-tools/compare/v1.7.2...HEAD
[1.7.2]: https://github.com/Arjile-Estate/dev-tools/compare/v1.7.1...v1.7.2
[1.7.1]: https://github.com/Arjile-Estate/dev-tools/compare/v1.7.0...v1.7.1
[1.7.0]: https://github.com/Arjile-Estate/dev-tools/compare/v1.6.2...v1.7.0
[1.5.0]: https://github.com/Arjile-Estate/dev-tools/compare/v1.2.0...v1.5.0
[1.2.0]: https://github.com/Arjile-Estate/dev-tools/compare/v1.1.1...v1.2.0
[1.1.1]: https://github.com/Arjile-Estate/dev-tools/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/Arjile-Estate/dev-tools/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.50.0...v1.0.0
[0.50.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.40.0...v0.50.0
[0.40.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.35.0...v0.40.0
[0.35.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.34.0...v0.35.0
[0.34.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.33.0...v0.34.0
[0.33.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.32.0...v0.33.0
[0.32.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.23.0...v0.31.0
[0.23.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.22.0...v0.23.0
[0.22.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.21.0...v0.22.0
[0.21.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.19.0...v0.20.0
[0.19.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.16.0...v0.19.0
[0.16.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/Arjile-Estate/dev-tools/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/Arjile-Estate/dev-tools/releases/tag/v0.11.0
