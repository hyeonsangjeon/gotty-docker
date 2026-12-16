# GoTTY Docker

Run a Linux terminal in your browser. Open a fresh Bash shell in each tab, or
use **tmux** to return to the same running job after closing the tab.

[한국어](docs/README.ko.md) | [Download images](#download-an-image) | [Compose examples](examples/README.md) | [Agent cockpit](docs/AGENT-COCKPIT.md) | [Releases](https://github.com/hyeonsangjeon/gotty-docker/releases)

## Try it locally

With Docker and Buildx installed, use Git and Make to start a **read-only** demo. No login,
host directory mounts or cloud account. The first run downloads and builds the image.

```sh
git clone https://github.com/hyeonsangjeon/gotty-docker.git
cd gotty-docker
make demo
```

Open **<http://127.0.0.1:8989/>**. Note the run ID, close the tab, and come back
ten seconds later. The ID stays the same and the elapsed time keeps climbing.
Press **Ctrl+C in the launching terminal** to stop and remove the container.

![A live GoTTY monitor showing the same run after reconnecting, with browser input disabled](assets/demo.gif)

The monitor shows the container's processes, not your computer's task manager.
Anyone who can reach the demo port can see its output. Keep it on loopback.

## Choose a terminal

Stop the previous command first, or change the port with `GOTTY_HOST_PORT=9090 make tmux`.

| Run from the checkout | What opens | When you close the tab |
| --- | --- | --- |
| `make demo` | A read-only container monitor | The monitor keeps running |
| `make shell` | An authenticated Bash shell | A new tab starts a new shell |
| `make tmux` | One authenticated session named `gotty` | Reopen the URL to reattach |

For `shell` and `tmux`, sign in as `gotty` with the temporary password printed in
your terminal. Set `GOTTY_USER` and `GOTTY_PASSWORD` yourself to reuse a login.
Non-interactive launches require `GOTTY_PASSWORD`. `make run` still works as an
alias for `make shell`.

In the browser, **Read only** or **Interactive** tells you whether typing is
enabled. **Display** changes the theme and font for this browser. On touch
devices, interactive sessions add keys such as Esc, Tab and Ctrl above the keyboard.

**tmux survives a disconnect, not a container restart.** Everyone attached to
the same tmux session shares input and output. Only give access to people you trust.

## Download an image

No build tools needed. Download **one** compressed Docker image and the
[checksums](https://github.com/hyeonsangjeon/gotty-docker/releases/download/v2.0.0/SHA256SUMS)
to the same directory. Don't use GitHub's “Source code” archives with `docker load`.

| Docker host | GoTTY Docker v2.0.0 |
| --- | --- |
| Intel or AMD, `linux/amd64` | [gotty-docker-linux-amd64.tar.gz](https://github.com/hyeonsangjeon/gotty-docker/releases/download/v2.0.0/gotty-docker-linux-amd64.tar.gz) |
| Apple Silicon or ARM64, `linux/arm64` | [gotty-docker-linux-arm64.tar.gz](https://github.com/hyeonsangjeon/gotty-docker/releases/download/v2.0.0/gotty-docker-linux-arm64.tar.gz) |

Set `arch` to `amd64` or `arm64`. On Linux without `shasum`, use
`sha256sum -c -` in place of `shasum -a 256 -c -`.

```sh
arch=amd64
file="gotty-docker-linux-$arch.tar.gz"
grep -F "  $file" SHA256SUMS | shasum -a 256 -c - &&
  docker load -i "$file" &&
  docker run --rm --init --pull=never -p 127.0.0.1:8989:8080 \
    -e GOTTY_MODE=monitor gotty-docker:v2.0.0
```

Use the [same local URL](http://127.0.0.1:8989/). The archive includes Ubuntu
26.04 and [GoTTY v1.11.0](https://github.com/sorenisanerd/gotty/releases/tag/v1.11.0).
The image version and the upstream GoTTY version are independent.

## Keep a local configuration

The root Compose preset requires a password in every mode. From the checkout:

```sh
test -f .env || cp .env.example .env
chmod 600 .env
```

Edit `.env` and set `GOTTY_PASSWORD`. For a shared session set `GOTTY_MODE=tmux`.
Then run `docker compose up -d --build`. Stop with `docker compose down`.
If you loaded a release, set `IMAGE=gotty-docker:v2.0.0` and use
`docker compose up -d --no-build` instead to preserve the downloaded image.

| I want to… | Start here |
| --- | --- |
| Display a specific command, configure a secret or serve a subpath | [Configuration](docs/configuration.md) |
| Try a random URL, local HTTPS or a shared session | [Runnable Compose examples](examples/README.md) |
| Work in a browser without publishing a host port | [Agent cockpit with Tailscale or Cloudflare Access](docs/AGENT-COCKPIT.md) |
| Put GoTTY behind an HTTPS proxy | [WebSocket proxy settings](docs/configuration.md#behind-a-reverse-proxy) |

### Upgrading from v1

Writable terminals now **stop with exit code 64** if credentials are missing.
Set a login or select `GOTTY_MODE=monitor`. Stop any old root Compose stack
before upgrading: the new project name is `gotty-local`. Published example ports
now bind to `127.0.0.1`. Clear `GOTTY_COMMAND` before selecting `tmux` or `monitor`.
Local builds use `gotty-docker:local`, not a Docker Hub alias.
See [what changed](CHANGELOG.md) before replacing a running container.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Build or startup fails | Run `make doctor`. Start Docker and make sure Buildx is installed. First builds need network access. |
| Port already in use | Stop the previous container, or try `GOTTY_HOST_PORT=9090 make demo` and open port `9090`. |
| Can see output but can't type | Check the access label. For input, stop the demo and run `make shell` or `make tmux`. |
| Sign-in prompt or HTTP 401 | Expected with Basic Auth. Use the current password. A private window avoids cached credentials. |
| Blank terminal behind a proxy | Confirm the WebSocket upgrade returns `101` and the proxy preserves the host and path. |
| Container exits immediately | Run `docker compose logs gotty` for the configuration error. Remove secrets before sharing logs. |

Basic Auth does not encrypt traffic. Read the [security notes](SECURITY.md)
before allowing access beyond your computer.

[Build and contribute](CONTRIBUTING.md) | [CI](https://github.com/hyeonsangjeon/gotty-docker/actions/workflows/ci.yml) | [Code of conduct](CODE_OF_CONDUCT.md) | [MIT license](LICENSE)
