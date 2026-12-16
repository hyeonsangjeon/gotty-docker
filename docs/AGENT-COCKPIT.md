# Agent cockpit

Start a job in a browser, close the tab and reconnect to the same `agent-cockpit`
tmux session while the container is running. Everyone who signs in shares the
shell, its files and any signed-in tools. Use this preset only with trusted users.

The [Compose file](../docker-compose.agent-cockpit.yml) publishes **no host
ports**. Choose one route to GoTTY:

| Profile | Browser access | Route inside Docker |
| --- | --- | --- |
| `tailscale` | Tailscale Serve over HTTPS, subject to your tailnet policy | Shared loopback at `127.0.0.1:8080` |
| `cloudflare` | Public hostname protected by Cloudflare Access | Tunnel to `http://gotty:8080` |

Both routes still require GoTTY Basic Auth. The image includes Bash and tmux.
Install clients such as Claude Code, Codex CLI or GitHub Copilot CLI separately
and sign in with your own account.

## Prepare the preset

From the **repository root**, use a recent Docker Compose with support for
inline `configs.content` (v2.23.1 or newer):

```sh
test -f .env.agent-cockpit || cp .env.agent-cockpit.example .env.agent-cockpit
chmod 600 .env.agent-cockpit
```

Edit `.env.agent-cockpit`. Set `GOTTY_PASSWORD` to a unique, strong password
and configure the provider you choose below. The default user is `cockpit`.
Compose rejects a blank password, but it cannot check provider credentials.
Keep this file private. Use `config -q` rather than printing a resolved config
that contains secrets.

The commands build GoTTY as `gotty-docker:local` and may pull the selected
provider's image. If you loaded the release with `docker load`, set
`IMAGE=gotty-docker:v2.0.0` in `.env.agent-cockpit` and replace `--build`
with **`--no-build`**. This also works with a local [derived image](#add-cli-tools).

## Option A · Tailscale Serve

1. In the [Tailscale admin console](https://login.tailscale.com/admin), enable
   MagicDNS and HTTPS certificates. Limit who can reach the node in your
   tailnet policy.
2. Create an auth key for the node and set `TS_AUTHKEY` in `.env.agent-cockpit`.
   Adjust `TS_HOSTNAME` or `TS_EXTRA_ARGS` if needed.
3. Start the profile:

```sh
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml --profile tailscale up -d --build
```

On an authorized device, open the node's HTTPS name from the admin console
(for example, `https://agent-cockpit.<your-tailnet>.ts.net`) and sign in to
GoTTY. The supplied Serve config disables Funnel. Userspace networking needs
neither `/dev/net/tun` nor `NET_ADMIN`.

## Option B · Cloudflare Tunnel with Access

1. In [Cloudflare Zero Trust](https://one.dash.cloudflare.com/), **protect the
   hostname first**. Create a self-hosted Access application for a hostname you
   control, require authentication and MFA, and limit access to trusted users.
2. Create a `cloudflared` tunnel. Set `CLOUDFLARE_TUNNEL_TOKEN` in
   `.env.agent-cockpit` and route the protected hostname to `http://gotty:8080`.
   A tunnel alone does not restrict who can visit the hostname.
3. Start the profile:

```sh
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml --profile cloudflare up -d --build
```

Visit the HTTPS hostname. Complete the Access sign-in, then sign in to GoTTY.
If Access isn't enforcing your policy, stop the profile and correct the policy
before using the shell.

## Check and stop

If you enabled `GOTTY_RANDOM_URL`, append the generated path from GoTTY's
logs to the provider's HTTPS hostname. Keep both sign-in checks in place.

The following commands select both profiles so they work with either choice.
Neither command starts a provider. Check the `PORTS` column for host bindings:
`8080/tcp` alone is internal; there should be no `host:port->8080/tcp`.

```sh
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml --profile tailscale --profile cloudflare ps
```

To stop the cockpit or switch providers, save your work first:

```sh
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml --profile tailscale --profile cloudflare down
```

**Stopping, restarting or recreating the container ends tmux and its jobs.**
Ordinary `down` keeps `cockpit-workspace` (`/workspace`), `cockpit-home`
(`/root`) and, for Tailscale, `tailscale-state` (`/var/lib/tailscale`). Keep
the same Compose project name when upgrading or moving the checkout to reuse
these volumes. Adding `-v` to `down` deletes the project's named volumes,
including any work and local credentials stored there.

## Work in several windows

This preset uses `GOTTY_MODE=shell` with the custom command
`tmux new-session -A -s agent-cockpit`. The built-in `tmux` mode uses the
session name `gotty` and does not take a custom command. The cockpit allows
four connections by default (`GOTTY_MAX_CONNECTION`).

Inside a fresh cockpit, create a window for each tool. These commands name
windows; start the installed clients yourself.

```sh
tmux rename-window claude
tmux new-window -d -n codex
tmux new-window -d -n copilot
tmux new-window -d -n shell
```

| Press `Ctrl-b`, then… | Action |
| --- | --- |
| `c` | Create a window |
| `n` / `p` | Next / previous window |
| `0` through `3` | Select a window in the layout above |
| `[` | Scroll through output (`q` to leave) |
| `d` | Detach this client |

For an automated layout, set `GOTTY_COMMAND` to run a script in `/workspace`.
GoTTY runs the command **per connection**, so create windows only for a new
session and attach to the existing one on reconnect.

## Add CLI tools

To preinstall tools, create a local `Dockerfile.cockpit`. Start from
`gotty-docker:local` after building the base, or use `FROM gotty-docker:v2.0.0`
if you loaded the release. For example:

```dockerfile
FROM gotty-docker:local
RUN apt-get update \
 && apt-get install -y --no-install-recommends git gh openssh-client ripgrep nodejs npm \
 && rm -rf /var/lib/apt/lists/*
```

The example installs supporting tools. For a client distributed through npm,
check its Node.js requirements first, then add the install step for the client
you use, for example `RUN npm install -g @openai/codex`. Build the derived
image from the repository root:

```sh
docker build -t gotty-docker:local .  # Skip if using the loaded release as the base.
docker build -f Dockerfile.cockpit -t gotty-cockpit:local .
```

Set `IMAGE=gotty-cockpit:local` in `.env.agent-cockpit` and start your chosen
profile with `--no-build` instead of `--build`. Otherwise Compose will rebuild
from the standard Dockerfile under your custom tag.

## Credentials and workspaces

- Sign in inside the container where the client supports it. Files under
  `/root` persist in `cockpit-home`. Keep credentials out of images and Git.
  A private `env_file` in a local override can pass client settings, but
  container environment variables are visible to Docker administrators.
- For GoTTY with Docker secrets, adapt a private copy of the preset. Replace
  the required `GOTTY_PASSWORD` mapping with `GOTTY_PASSWORD_FILE` pointing
  to the mounted secret, or replace both login fields with
  `GOTTY_CREDENTIAL_FILE` for a `user:password` file. A second Compose file
  alone won't remove the original file's password check.
- The preset drops Linux capabilities and sets `no-new-privileges`. GoTTY
  also runs with an init process and a 256-process limit. Don't add published
  ports, the Docker socket or sensitive host directories.

By default, edits stay in the `cockpit-workspace` volume. To work on one
trusted host checkout instead, put this in a local `cockpit.override.yml` at
the repository root. Replace the source with its absolute path; edits from
the browser will write directly to that directory.

```yaml
services:
  gotty:
    volumes:
      - type: bind
        source: /absolute/path/to/project
        target: /workspace
        bind:
          create_host_path: false
```

Add `-f cockpit.override.yml` **after** `-f docker-compose.agent-cockpit.yml`
on every command. This replaces the `/workspace` mount without copying data
from the named volume.
