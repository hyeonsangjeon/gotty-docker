# GoTTY Compose examples

Run these commands from the **repository root**. Each example has its own Compose
project and binds only to `127.0.0.1`. The commands build `gotty-docker:local`
from this checkout.

Already loaded the [v2.0.0 release](https://github.com/hyeonsangjeon/gotty-docker/releases/tag/v2.0.0)?
Run `export IMAGE=gotty-docker:v2.0.0` and **replace `--build` with `--no-build`**
to use that local image without overwriting its tag.

## Watch a task survive a closed tab

```sh
docker compose -f examples/read-only-monitor.compose.yml up -d --build
```

Open <http://127.0.0.1:8990> and note the **Run** ID. Close every tab, wait a
few seconds, then reopen it. The ID stays the same and **Elapsed** includes
the time you were away. The monitor runs inside tmux until the task or
container stops.

This example needs no password. Anyone who can reach the port can watch the
container, but browser input is disabled.

Stop: `docker compose -f examples/read-only-monitor.compose.yml down`

## Set up sign-in for the interactive examples

```sh
test -f .env || cp .env.example .env
chmod 600 .env
```

Edit `.env` and set `GOTTY_PASSWORD` to a unique, strong password. Sign in as
`gotty` unless you changed `GOTTY_USER`. Keep the file for the `down` command.
Each example selects its own mode, regardless of `GOTTY_MODE` in `.env`.

### One Bash shell per tab

```sh
docker compose --env-file .env -f examples/basic-auth-shell.compose.yml up -d --build
```

Open <http://127.0.0.1:8989>. The [root preset](../docker-compose.yml) uses this
port too, so stop it first if it's running.

Stop: `docker compose --env-file .env -f examples/basic-auth-shell.compose.yml down`

### One shared tmux session

```sh
docker compose --env-file .env -f examples/tmux-shared-session.compose.yml up -d --build
```

Open <http://127.0.0.1:8991> in two tabs. Both can type into the same `gotty`
session. Up to eight clients can connect. Closing a tab detaches that client;
stopping the container ends the session.

Stop: `docker compose --env-file .env -f examples/tmux-shared-session.compose.yml down`

### Shell at a random path

```sh
docker compose --env-file .env -f examples/random-url.compose.yml up -d --build
docker compose --env-file .env -f examples/random-url.compose.yml logs gotty
```

Append the generated path from the logs to `http://127.0.0.1:8992`. Use the
host port `8992`, not the container's `8080`. The path does not replace sign-in.

Stop: `docker compose --env-file .env -f examples/random-url.compose.yml down`

### HTTPS with a local certificate

The OpenSSL helper creates or replaces a 30-day certificate and private key
in `examples/certs/`. The container mounts that directory read-only.

```sh
./examples/make-self-signed-cert.sh
docker compose --env-file .env -f examples/tls-self-signed.compose.yml up -d --build
```

Open <https://127.0.0.1:8993>. The browser won't trust a self-signed certificate
by default. Use this example only for local testing.

Stop: `docker compose --env-file .env -f examples/tls-self-signed.compose.yml down`

## Beyond the examples

- **Custom command or authenticated monitor:** use [the root preset](../.env.example)
  with `docker compose up -d --build` and `docker compose down`. It requires a
  password in all modes. Set `GOTTY_MODE` to `shell`, `tmux` or `monitor`. Only
  `shell` accepts `GOTTY_COMMAND`; set `GOTTY_PERMIT_WRITE=false` for a read-only
  custom command. For `monitor`, clear the command and omit `GOTTY_PERMIT_WRITE`.
- **Agent cockpit:** follow [the setup guide](../docs/AGENT-COCKPIT.md) for a
  named tmux session behind Tailscale Serve or Cloudflare Tunnel with Access.
  Neither profile publishes a host port.
