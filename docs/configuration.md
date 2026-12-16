# Configure GoTTY Docker

[Quick start](../README.md#try-it-locally) | [Compose examples](../examples/README.md) | [Agent cockpit](AGENT-COCKPIT.md)

The image runs `/usr/local/bin/run_gotty.sh` by default. Set variables with
`docker run -e`, or add them to `environment` in your Compose service. A Compose
`.env` file supplies values for the variables the service references; it does
not pass every line into the container. The Make shortcuts don't read `.env`.

## Choose what a browser opens

| `GOTTY_MODE` | Process | Input |
| --- | --- | --- |
| `shell` (default) | A separate login Bash for each connection, or `GOTTY_COMMAND` | On unless `GOTTY_PERMIT_WRITE=false` |
| `tmux` | All clients attach to the `gotty` tmux session | On unless `GOTTY_PERMIT_WRITE=false` |
| `monitor` | A shared live process monitor in the `monitor` tmux session | Always off |

The monitor starts on the first visit. Its run ID identifies this process,
not a login or a token. Elapsed time counts from process start. CPU time is
cumulative, not a percentage. Container totals can show `n/a` without a
private cgroup v2 view. Process RSS is resident memory and can include shared
pages; the rows don't add up to container memory.

For another read-only program, use `shell` and pass a command. This example
uses the image from `make build`:

```sh
docker run --rm --init -p 127.0.0.1:8989:8080 \
  -e GOTTY_PERMIT_WRITE=false -e 'GOTTY_COMMAND=top -d 2' \
  -e 'GOTTY_TITLE_FORMAT=Processes' gotty-docker:local
```

`GOTTY_COMMAND` is a Bash command string executed once per connection. Only
use commands you trust. Do not put secrets in the string. Read-only stops
browser input, **not** the command's own side effects. For a custom tmux
session name, use `shell` and `GOTTY_COMMAND=tmux new-session -A -s myjob`.
Leave `GOTTY_COMMAND` unset in `monitor` and `tmux` modes.

## Authentication

Writable terminals require a login. Read-only terminals accept the same
settings. Choose one source; the first configured source wins:

| Priority | Variables | Contents |
| --- | --- | --- |
| 1 | `GOTTY_CREDENTIAL_FILE` | Path to a `user:password` file inside the container |
| 2 | `GOTTY_CREDENTIAL` | `user:password` |
| 3 | `GOTTY_USER` and `GOTTY_PASSWORD_FILE` | Username and path to a password file |
| 4 | `GOTTY_USER` and `GOTTY_PASSWORD` | Separate values |

Use one nonempty line per file. LF, CRLF and no final newline work.
Spaces are preserved. A colon can be in the password but not the username.
Avoid apostrophes, backslashes and control characters in either field. GoTTY
v1.11 cannot pass these reliably to the browser, so startup rejects them.
The entrypoint rejects empty, missing or multiline secret files instead of
falling back to another credential.

For example, mount an existing password file from outside the checkout:

```sh
docker run --rm --init -p 127.0.0.1:8989:8080 \
  --mount "type=bind,src=$HOME/.gotty-password,dst=/run/secrets/password,readonly" \
  -e GOTTY_USER=gotty -e GOTTY_PASSWORD_FILE=/run/secrets/password \
  -e GOTTY_MODE=tmux gotty-docker:local
```

Only trusted users should have shell access. A read-only mount prevents
writes, not reads. See the [security checklist](../SECURITY.md).

## Network and browser settings

Use `true` and `false` for switches. Most settings below go straight to
[upstream GoTTY](https://github.com/sorenisanerd/gotty/blob/v1.11.0/README.md#options).

| Variable | Default | Meaning |
| --- | --- | --- |
| `GOTTY_HOST_PORT` | `8989` | Host port for the Make shortcuts and root Compose file. With `docker run`, choose the host port in `-p`. |
| `GOTTY_ADDRESS`, `GOTTY_PORT` | `0.0.0.0`, `8080` | Listen address and port **inside** the container. Match the right side of `-p` to this port. |
| `GOTTY_PATH` | `/` | Base path such as `/terminal/`. Use simple path segments, without a query string. |
| `GOTTY_RANDOM_URL` | `false` | Generate a new path on startup instead of using `GOTTY_PATH`. Find it in the container log. It is not a password. |
| `GOTTY_RANDOM_URL_LENGTH` | `8` | Number of characters in a generated path, from 1 to 256. |
| `GOTTY_TITLE_FORMAT` | Based on mode | Browser title and toolbar label. |
| `GOTTY_INDEX` | Bundled terminal | Set `-e GOTTY_INDEX=` for the upstream page, or specify a mounted custom template path. |
| `GOTTY_MOBILE_KEYS`, `GOTTY_CONFIRM_CLOSE` | `true` | Show extra keys on touch keyboards when writable; warn before closing a connected page. |
| `GOTTY_RECONNECT` | `true` | Reconnect the browser after a lost connection. Only tmux can reattach to the previous process. |
| `GOTTY_MAX_CONNECTION` | `0` | Simultaneous client limit, up to nine decimal digits; `0` means unlimited. |
| `GOTTY_ONCE`, `GOTTY_TIMEOUT` | `false`, `0` | Stop after one client disconnects, or after waiting for a client for this many seconds (up to nine digits, `0` disables the timer). |
| `GOTTY_TLS` | `false` | Serve HTTPS directly. Set `GOTTY_TLS_CRT` and `GOTTY_TLS_KEY` to mounted files. See the [local TLS example](../examples/README.md#https-with-a-local-certificate). |

The Docker health check uses the container's address, port, path and TLS
setting. It expects `401` when credentials are configured, `200` on an
anonymous page, or `404` at `/` for an anonymous random path. It does not
sign in, validate a certificate chain or prove the command runs in a browser.

## Behind a reverse proxy

Keep the host binding on loopback, use authentication and terminate HTTPS
at the proxy. An HTTP `200` for the page isn't enough: the relative `ws`
request needs a WebSocket upgrade (`101 Switching Protocols`). Preserve
`Host` and the full path. If the browser uses `/terminal/`, set
`GOTTY_PATH=/terminal/` and don't strip that prefix.

**Caddy** on the Docker host:

```caddy
term.example.com {
    reverse_proxy 127.0.0.1:8989
}
```

**Nginx** inside an existing HTTPS server block:

```nginx
location / {
    proxy_pass http://127.0.0.1:8989;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_set_header Host $http_host;
    proxy_read_timeout 86400;
}
```

**Traefik** on a shared Docker network: omit the host `ports` mapping.
For a configured `websecure` entry point and `le` certificate resolver:

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.gotty.rule=Host(`term.example.com`)"
  - "traefik.http.routers.gotty.entrypoints=websecure"
  - "traefik.http.routers.gotty.tls.certresolver=le"
  - "traefik.http.services.gotty.loadbalancer.server.port=8080"
```
