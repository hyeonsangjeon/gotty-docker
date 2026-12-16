#!/usr/bin/env bash
set -euo pipefail

address="${GOTTY_ADDRESS:-0.0.0.0}"
host="${address%%,*}"
case "$host" in
  0.0.0.0) host=127.0.0.1 ;;
  ::) host='[::1]' ;;
  *:*) host="[$host]" ;;
esac

scheme=http
args=(--noproxy '*' --max-time 4 --silent --show-error)
if [[ "${GOTTY_TLS:-false}" == true ]]; then
  scheme=https
  args+=(--insecure)
fi

# Docker runs this process with the original env, before entrypoint defaults.
path="${GOTTY_PATH:-/}"
path="/${path#/}"
url="$scheme://$host:${GOTTY_PORT:-8080}${path%/}/"
status="$(curl "${args[@]}" --output /dev/null --write-out '%{http_code}' "$url")"
if [[ -n "${GOTTY_USER:-}${GOTTY_CREDENTIAL:-}${GOTTY_CREDENTIAL_FILE:-}" ]]; then
  expected=401
elif [[ "${GOTTY_RANDOM_URL:-false}" == true ]]; then
  # The anonymous random route deliberately leaves / unmapped.
  expected=404
else
  expected=200
fi
if [[ "$status" != "$expected" ]]; then
  echo "GoTTY: expected HTTP $expected, received $status" >&2
  exit 1
fi
