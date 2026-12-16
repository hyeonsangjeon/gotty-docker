# Security Policy

GoTTY serves an interactive terminal over HTTP/WebSocket. A misconfigured
deployment is equivalent to handing out a remote shell, so please treat this
image accordingly.

## Reporting a vulnerability

Please **do not** open a public issue for security problems.

- Use GitHub's [private vulnerability reporting](https://github.com/hyeonsangjeon/gotty-docker/security/advisories/new) for this repository, or
- email the maintainer at **wingnut0310@gmail.com** with the details and reproduction steps.

You can expect an acknowledgement within a few days. Once a fix is available we
will credit reporters who want to be named.

Note that this repository packages the upstream
[`sorenisanerd/gotty`](https://github.com/sorenisanerd/gotty) binary. Bugs in
GoTTY itself should also be reported upstream; we will pull in fixed releases.

## Supported versions

Use the [latest GitHub release](https://github.com/hyeonsangjeon/gotty-docker/releases/latest).
Updates ship as new releases, not replacements for old archives. A Docker Hub
tag may lag behind the release.

## Hardening checklist

The defaults in this repo are aimed at being safe on `localhost`. Before you
expose the container anywhere else:

- **Start with loopback.** The bundled examples publish to `127.0.0.1` or
  publish no host ports. Docker's `-p 8989:8080` alone can expose the terminal on
  every interface. Use `-p 127.0.0.1:8989:8080` for local use.
- **Require authentication.** The v2 startup script refuses writable terminals
  without `GOTTY_USER` + `GOTTY_PASSWORD`, `GOTTY_CREDENTIAL`, or matching
  secret files. Overriding the container command bypasses this script.
  A read-only view still reveals everything the command displays. Use the
  password-free demo only on a trusted local machine.
- **Never run Basic Auth over plain HTTP across a network.** Credentials are
  base64, not encrypted. Use the TLS example or, preferably, a reverse proxy
  (Caddy, Traefik, Nginx) terminating HTTPS.
- **Treat all participants as trusted.** This is a single-user environment.
  Even separate shells share a container; a shared tmux session also shares
  input and scrollback. Closing the tab does not sign you out of HTTP Basic
  Auth or stop the tmux process.
- **Scope what the shell can reach.** Avoid mounting sensitive host paths or the
  Docker socket, drop capabilities, and consider `--read-only` plus a
  non-privileged `--user` for the container.
- **Protect secrets.** Use mounted secret files rather than literals in shell
  commands or tracked files. Docker administrators can inspect container
  environments. Keep secrets out of `GOTTY_COMMAND`, logs and screenshots.
- **Rotate credentials** and prefer long, randomly generated passwords
  (`openssl rand -base64 24`).

## Image provenance

The Dockerfile checks the GoTTY download against the upstream `SHA256SUMS`.
GitHub Actions tests each architecture before archiving the image. Verify your
download against the `SHA256SUMS` file from the same release before `docker load`.
Checksums detect a damaged or mismatched download, not a compromised publisher.
