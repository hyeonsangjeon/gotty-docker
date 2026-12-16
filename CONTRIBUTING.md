# Contributing to GoTTY Docker

Branch from `master` and keep changes focused. The container packages the
upstream GoTTY binary, so prefer its built-in features over another service
or client implementation. See the [code of conduct](CODE_OF_CONDUCT.md) and
report security issues [privately](SECURITY.md).

## Run a checkout

Use Docker with Buildx, Bash and Make. The first build needs internet access.

```sh
make doctor
make demo
```

Open <http://127.0.0.1:8989/>, close the tab, and check that the same monitor
is still running when you reconnect. Stop the container with Ctrl+C in the
host terminal. `make shell` and `make tmux` use OpenSSL for temporary passwords
unless you already set `GOTTY_PASSWORD`.

`make build` loads `gotty-docker:local`. Set `LOCAL_IMAGE` to use a different
local tag. Update the default GoTTY version in the Dockerfile, not in each
Compose file or CI job.

## Before opening a pull request

`make check` runs the four targets below. You'll need Docker Compose, curl
and OpenSSL in addition to the build prerequisites.

| Command | Checks |
| --- | --- |
| `make lint` | Hadolint and ShellCheck, run in disposable containers |
| `make test` | Launcher and entrypoint behavior without a live server |
| `make validate` | All Compose files, including both agent cockpit profiles |
| `make smoke` | Image build, login, monitor, nested and random paths, file credentials and TLS |

To test an already loaded image, run `bash tests/smoke.sh gotty-docker:local`.
The tests allocate temporary loopback ports and clean up their own containers.
They don't start a tunnel provider.

For browser changes, use installed Chrome and Python with Playwright. CI runs
this on amd64; both native architectures run the image smoke tests.

```sh
uv run --python 3.12 --with playwright==1.66.0 python tests/browser.py gotty-docker:local
```

To regenerate the README GIF and social preview, capture the actual demo, not
an interactive session or a terminal containing private data:

```sh
frames="$(mktemp -d)"
uv run --python 3.12 --with playwright==1.66.0 python tests/browser.py gotty-docker:local --frames "$frames"
uv run --python 3.12 --with pillow python scripts/render_assets.py "$frames"
```

Include the relevant commands and results in the PR template. Update the
English and [Korean](docs/README.ko.md) quick starts if behavior changes, and
add user-facing changes under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).

## Release process

1. Use a distribution version independent of the upstream GoTTY version.
   Update the changelog, download links and example image references.
2. After CI passes on the merge commit, push a new `vMAJOR.MINOR.PATCH` tag
   for that exact commit on `master`. Don't move an existing release tag.
3. The tag workflow builds and tests on native amd64 and arm64 runners, then
   saves those same images as Docker archives. The final job verifies ancestry
   and creates a **draft** GitHub release with both archives and `SHA256SUMS`.
4. Check the draft downloads, add release notes and publish. Verify both public
   downloads against the checksums and the OCI revision against the tag.

Docker Hub is an optional mirror under `modenaf360/gotty-docker` and the
legacy `modenaf360/gotty` name. The mirror job only pushes when both
`DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` are configured. It is not the
source of GitHub release archives. `make push` is a separate manual operation
that needs Docker Hub credentials and publishes both aliases.
