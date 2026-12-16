#!/usr/bin/env bash
set +x
set -euo pipefail

fail() {
  printf 'GoTTY: %s\n' "$1" >&2
  exit "${2:-64}"
}

usage='Usage: make demo | make shell | make tmux | make doctor'
[[ $# -eq 2 && -n ${2:-} && $2 != -* ]] || fail "$usage"

port=${GOTTY_HOST_PORT-8989}
if [[ ! $port =~ ^[0-9]{1,5}$ ]] || (( 10#$port < 1 || 10#$port > 65535 )); then
  fail 'GOTTY_HOST_PORT must be a number from 1 to 65535 (for example, 8989).'
fi
port=$((10#$port))
command -v docker >/dev/null || fail 'Docker CLI not found. Install Docker and run make doctor.' 127

case $1 in
  doctor)
    docker info >/dev/null || fail 'Start the Docker engine, then run make doctor again.' "$?"
    printf 'Docker engine: reachable\n'
    docker buildx version >/dev/null || fail 'Install Docker Buildx to build the local image.' "$?"
    printf 'Buildx: available\n'
    if docker compose version >/dev/null 2>&1; then
      printf 'Compose: available (optional)\n'
    else
      printf 'Compose: not found (optional)\n'
    fi
    if ! command -v openssl >/dev/null; then
      printf 'OpenSSL not found. Set GOTTY_PASSWORD for make shell or make tmux.\n'
    fi
    printf 'Local address: 127.0.0.1:%s (change with GOTTY_HOST_PORT)\n' "$port"
    printf 'Try make demo for a read-only monitor.\n'
    exit 0
    ;;
  demo)
    mode=monitor
    title='Read-only monitor'
    unset GOTTY_USER GOTTY_PASSWORD GOTTY_PASSWORD_FILE GOTTY_CREDENTIAL GOTTY_CREDENTIAL_FILE GOTTY_COMMAND
    ;;
  shell) mode=shell; title='Interactive shell' ;;
  tmux) mode=tmux; title='Shared tmux' ;;
  *) fail "$usage" ;;
esac

args=(--rm --init --pull=never --cap-drop=ALL --security-opt=no-new-privileges
      --publish "127.0.0.1:${port}:8080" --env "GOTTY_MODE=$mode")

if [[ $mode != monitor ]]; then
  user_hint=${GOTTY_USER:+from GOTTY_USER}
  GOTTY_USER=${GOTTY_USER:-gotty}
  password_hint='Password: from GOTTY_PASSWORD'
  if [[ -z ${GOTTY_PASSWORD:-} ]]; then
    [[ -t 0 && -t 1 ]] || fail "Set GOTTY_PASSWORD to run make $1 without an interactive terminal."
    command -v openssl >/dev/null || fail 'Set GOTTY_PASSWORD or install OpenSSL for a temporary password.' 1
    if ! GOTTY_PASSWORD=$(openssl rand -hex 16) || [[ -z $GOTTY_PASSWORD ]]; then
      fail 'Could not generate a temporary password. Set GOTTY_PASSWORD and try again.' 1
    fi
    password_hint="Temporary password: $GOTTY_PASSWORD"
  fi
  export GOTTY_USER GOTTY_PASSWORD
  args+=(--env GOTTY_USER --env GOTTY_PASSWORD)
  if [[ $mode == shell && -n ${GOTTY_COMMAND:-} ]]; then
    args+=(--env GOTTY_COMMAND)
  fi
fi

printf 'GoTTY | %s\n' "$title"
if [[ $mode != monitor ]]; then
  printf 'Username: %s\n%s\n' "${user_hint:-gotty}" "$password_hint"
fi
printf 'Open http://127.0.0.1:%s/ once GoTTY starts. Press Ctrl+C to stop.\n' "$port"
exec docker run "${args[@]}" "$2"
