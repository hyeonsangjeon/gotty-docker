# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.0.0] - 2026-12-17

### Upgrade notes

- **Writable terminals require a login.** The default startup script now exits
  `64` instead of opening an unauthenticated shell. For a local, read-only
  demo, use `make demo` or `GOTTY_MODE=monitor`.
- Local examples now publish only on `127.0.0.1`. Stop the old Compose project
  before switching: the new root project is `gotty-local`, and each example
  has a distinct name. The agent cockpit keeps its existing volume names.
- `make build` produces `gotty-docker:local`. [GitHub release downloads](https://github.com/hyeonsangjeon/gotty-docker/releases)
  use the distribution version (`gotty-docker:v2.0.0`), independent of GoTTY.

### Added

- `make demo`, `make shell`, `make tmux` and `make doctor`. Interactive
  launches can generate a temporary password without writing a `.env` file.
- A live container monitor with a run ID and elapsed time. Reopening the
  browser reattaches to the same task while the container is running.
- A responsive toolbar with a read-only or interactive label, keyboard
  controls for display preferences and full screen where supported.
- An [agent cockpit](docs/AGENT-COCKPIT.md) Compose preset with no published
  host ports, named volumes and a choice of Tailscale Serve or Cloudflare Tunnel.
- Native amd64 and arm64 image tests, checked Docker archives and `SHA256SUMS`
  for GitHub Releases. Docker Hub publishing is optional.
- [Korean quick start](docs/README.ko.md), runnable examples, browser
  regression tests and contributor guides.

### Changed

- Updated GoTTY to `v1.11.0` with extra touch keyboard keys and close
  confirmation. Set `GOTTY_INDEX=` to use the upstream page.
- Invalid credentials or conflicting modes now stop at startup. Keep
  `GOTTY_COMMAND` for `shell` mode. Files must contain a single nonempty line.
- Replaced the scripted demo with a capture of a real disconnect and reconnect.

### Fixed

- Secret files work with CRLF or no final newline. Credentials are no longer
  passed as GoTTY command-line arguments or inherited by the terminal command.
- Health checks account for non-root paths, random URLs, custom addresses,
  TLS and the configured authentication state.
- Smoke tests wait for readiness on disposable loopback ports rather than
  sleeping a fixed time on a shared port.

## [1.8.0] - 2026-06-21

The "revival" release. The project moved from an unmaintained 2016 image to a
modern, multi-architecture build.

### Changed
- Upgraded the base image from Ubuntu `14.04` to Ubuntu `26.04`.
- Replaced the original `yudai/gotty v1.0.1` binary with the maintained
  `sorenisanerd/gotty v1.8.0` fork.
- Reworked the entrypoint to support Basic Auth via `GOTTY_USER` +
  `GOTTY_PASSWORD`, `GOTTY_CREDENTIAL`, or Docker secret files.

### Added
- `linux/amd64` and `linux/arm64` image publishing.
- Checksum verification of the GoTTY release tarball against upstream
  `SHA256SUMS` during build.
- Container `HEALTHCHECK` that treats `200` and `401` as healthy.
- Runnable Compose examples: authenticated shell, read-only monitor, shared
  `tmux`, random URL, and self-signed TLS.
- `Makefile`, `docker-compose.yml`, `.env.example`, and generated README assets.
- GitHub Actions workflow for multi-architecture Docker Hub publishing.

## [1.0.1] - 2016

Original release built on Ubuntu 14.04 with `yudai/gotty`.

[Unreleased]: https://github.com/hyeonsangjeon/gotty-docker/compare/v2.0.0...HEAD
[2.0.0]: https://github.com/hyeonsangjeon/gotty-docker/releases/tag/v2.0.0
[1.8.0]: https://github.com/hyeonsangjeon/gotty-docker/releases/tag/v1.8.0
[1.0.1]: https://github.com/hyeonsangjeon/gotty-docker
