# Remote Coding Agent Web Cockpit

Run persistent `tmux` sessions for CLI coding agents (**Claude Code**, **OpenAI Codex CLI**, **GitHub Copilot CLI**) inside Docker and reach them from any browser — laptop, tablet, or phone — with **zero open public TCP ports** on your host.

```text
                       ┌──────────────────────────────────────┐
                       │   Option A: Tailscale Serve          │
                       │   (Tailnet-only HTTPS, no Funnel)    │
  Browser / Tablet ────┼──► https://agent-cockpit.<tailnet>   │───┐
  (WebSocket + Auth)   │                                      │   │
                       │   Option B: Cloudflare Tunnel        │   ▼
                       │   (+ Cloudflare Access SSO / MFA)    │  GoTTY (:8080, NO host ports)
                       └──► https://cockpit.example.com       │──► tmux session: agent-cockpit
                       └──────────────────────────────────────┘     ├── 0: claude
                                                                    ├── 1: codex
                                                                    ├── 2: copilot
                                                                    └── 3: shell (/workspace)
```

## Why This Preset Exists

- **Zero public listening ports:** `docker-compose.agent-cockpit.yml` defines no `ports:` mappings. Neither `0.0.0.0` nor a firewall hole is opened on your machine.
- **Persistent `tmux` sessions:** Closing a laptop lid, switching Wi-Fi, or checking in from a tablet reattaches to the exact same `agent-cockpit` `tmux` session without interrupting long-running agent tasks.
- **Defense in depth:**
  - Outer transport & identity: **Tailscale Serve** (tailnet-private TLS with `"AllowFunnel": false`) or **Cloudflare Tunnel** (paired with a **Cloudflare Access** Zero Trust policy).
  - Inner application auth: GoTTY **Basic Auth** defaults to `GOTTY_USER=cockpit`, so `run_gotty.sh` fails closed (exit `64`) if `GOTTY_PASSWORD` or `GOTTY_CREDENTIAL` is omitted.
  - Container hardening: `cap_drop: [ALL]`, `no-new-privileges:true`, `pids_limit: 256`, `init: true` for zombie-process reaping, and `TS_USERSPACE=true` (no `/dev/net/tun` or `NET_ADMIN` needed).
- **Lean base image preserved:** The base `modenaf360/gotty-docker:latest` image stays minimal (`Ubuntu 26.04 + GoTTY v1.8.0 + tmux`). You can install coding-agent CLIs into the persisted `cockpit-home` volume or build a tiny derived image (shown below).

---

## Quick Start

### 1. Create your environment file

```console
cp .env.agent-cockpit.example .env.agent-cockpit
chmod 600 .env.agent-cockpit
```

Generate a strong GoTTY password and set `GOTTY_PASSWORD` in `.env.agent-cockpit`:

```console
openssl rand -base64 24
```

> `.env.agent-cockpit` is git-ignored via `.env.*`. Never commit it.

### 2. Choose one private ingress transport

#### Option A — Tailscale Serve (Recommended for personal / team tailnets)

Prerequisites in the [Tailscale Admin Console](https://login.tailscale.com/admin):

1. Enable **MagicDNS** and **HTTPS Certificates** under **DNS**.
2. Create an auth key under **Settings → Keys** (prefer a tagged key such as `tag:agent-cockpit` with narrow ACLs).
3. Put `TS_AUTHKEY` (and optional `TS_HOSTNAME` / `TS_EXTRA_ARGS`) in `.env.agent-cockpit`.

Start the cockpit:

```console
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml \
  --profile tailscale up -d
```

Open `https://<TS_HOSTNAME>.<your-tailnet>.ts.net` from any device on your tailnet and sign in with `GOTTY_USER` / `GOTTY_PASSWORD`.

The bundled inline `tailscale_serve` config enforces `"AllowFunnel": false`, so the terminal is **never** exposed to the public internet.

#### Option B — Cloudflare Tunnel + Cloudflare Access

Prerequisites in the [Cloudflare Zero Trust Dashboard](https://one.dash.cloudflare.com/):

1. Go to **Networks → Tunnels → Create a tunnel** (`Cloudflared`) and copy the tunnel token into `CLOUDFLARE_TUNNEL_TOKEN` in `.env.agent-cockpit`.
2. Add a **Public Hostname** (for example `cockpit.example.com`) pointing to service:
   - **Type:** `HTTP`
   - **URL:** `gotty:8080`
3. **Mandatory hardening:** Create a **Cloudflare Access** self-hosted application for `cockpit.example.com` requiring your IdP / GitHub / email OTP + MFA before traffic reaches GoTTY.

Start the cockpit:

```console
docker compose --env-file .env.agent-cockpit \
  -f docker-compose.agent-cockpit.yml \
  --profile cloudflare up -d
```

Open `https://cockpit.example.com`, complete Cloudflare Access login, then sign in with `GOTTY_USER` / `GOTTY_PASSWORD`.

---

## Multi-Agent `tmux` Workflow

The preset starts with `GOTTY_COMMAND=tmux new-session -A -s agent-cockpit`. Inside the browser terminal, organize one window per coding agent so each agent keeps its own scrollback and tool stream:

```console
# Inside the agent-cockpit tmux session:
tmux rename-window -t agent-cockpit:0 claude
tmux new-window    -t agent-cockpit   -n codex
tmux new-window    -t agent-cockpit   -n copilot
tmux new-window    -t agent-cockpit   -n shell
```

Useful `tmux` shortcuts in GoTTY:

| Keys | Action |
| --- | --- |
| `Ctrl-b c` | Create a new window |
| `Ctrl-b n` / `Ctrl-b p` | Next / previous agent window |
| `Ctrl-b 0`..`3` | Jump directly to `claude`, `codex`, `copilot`, or `shell` |
| `Ctrl-b [` | Enter copy/scroll mode (`q` to exit) |
| `Ctrl-b d` | Detach while leaving all agents running |

To bootstrap the four windows automatically on container start, set a custom `GOTTY_COMMAND` in `.env.agent-cockpit` or mount a short startup script into `/workspace`.

---

## Building a Derived Image with Coding Agent CLIs

The upstream `modenaf360/gotty-docker` image intentionally avoids bundling third-party agent binaries so it stays fast and small. Create a local `Dockerfile.cockpit` when you want `git`, Node.js, GitHub CLI, and your preferred coding-agent CLIs baked into an immutable image:

```dockerfile
FROM modenaf360/gotty-docker:v1.8.0-ubuntu26.04

RUN set -eux; \
    export DEBIAN_FRONTEND=noninteractive; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        git \
        gh \
        openssh-client \
        ripgrep \
        nodejs \
        npm; \
    rm -rf /var/lib/apt/lists/*

# Install the coding-agent CLIs you actually use:
RUN npm install -g \
    @anthropic-ai/claude-code \
    @openai/codex \
    @github/copilot
```

Build and point `.env.agent-cockpit` at it:

```console
docker build -f Dockerfile.cockpit -t local/gotty-agent-cockpit:latest .
# Set IMAGE=local/gotty-agent-cockpit:latest in .env.agent-cockpit
```

### Passing Agent Credentials Safely

Avoid putting raw API keys in compose files committed to Git. Instead:

- Authenticate interactively inside the persistent `cockpit-home` volume (`claude`, `codex`, `gh auth login`, `copilot`), **or**
- Pass a local git-ignored `env_file` via a `docker-compose.override.yml`, **or**
- Use Docker secrets with `GOTTY_PASSWORD_FILE` / `GOTTY_CREDENTIAL_FILE` (secret files without trailing newlines or with CRLF endings are handled safely by `run_gotty.sh`).

### Mounting a Host Workspace (Optional)

By default the preset isolates agent work inside the named `cockpit-workspace` volume. If you want agents to edit a specific host project directory, add a local `docker-compose.override.yml`:

```yaml
services:
  gotty:
    volumes:
      - /path/to/your/repos:/workspace
```

---

## Security Checklist

- **Never add a `ports:` block** that binds `0.0.0.0:8080` on a public server.
- **Keep GoTTY Basic Auth enabled** even behind Tailscale or Cloudflare Access (defense in depth). Set `GOTTY_RANDOM_URL=true` if you also want an unguessable URL path.
- **Keep `"AllowFunnel": false`** in the Tailscale Serve config so the cockpit never leaks outside your tailnet.
- **Always attach a Cloudflare Access policy** when using the `cloudflare` profile — a bare Cloudflare Tunnel without Access exposes the GoTTY endpoint to the public internet.
- **Never mount `/var/run/docker.sock`** into an agent cockpit container unless you explicitly trust the agent with root-equivalent host control.
- **Verify zero published ports** after startup:
  ```console
  docker compose -f docker-compose.agent-cockpit.yml ps
  ```
  The `PORTS` column should show no host bindings (only internal `8080/tcp`).

## Stopping and Cleaning Up

```console
# Stop containers (preserves workspace, home, and Tailscale state volumes)
docker compose -f docker-compose.agent-cockpit.yml --profile tailscale --profile cloudflare down

# Also remove persistent volumes
docker compose -f docker-compose.agent-cockpit.yml --profile tailscale --profile cloudflare down -v
```
