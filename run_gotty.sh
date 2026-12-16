#!/usr/bin/env bash
set -euo pipefail

: "${GOTTY_BIN:=/usr/local/bin/gotty}"

config_error() {
  echo "GoTTY: $1" >&2
  exit 64
}

read_secret_file() {
  local file="$1" value="" extra=""
  [[ -f "$file" && -r "$file" ]] || config_error "Cannot read secret file: $file"
  {
    IFS= read -r value || [[ -n "$value" ]] || config_error "Secret file is empty: $file"
    if IFS= read -r extra || [[ -n "$extra" ]]; then
      config_error "Expected one line in secret file: $file"
    fi
  } < "$file"
  value=${value%$'\r'}
  [[ -n "$value" ]] || config_error "Secret file is empty: $file"
  printf '%s' "$value"
}

check_bool() {
  [[ "$2" == true || "$2" == false ]] || config_error "Set $1 to true or false."
}

check_count() {
  [[ "$2" =~ ^(0|[1-9][0-9]{0,8})$ ]] || config_error "Set $1 to a nonnegative decimal number (up to 9 digits)."
}

mode="${GOTTY_MODE:-shell}"
if [[ "$mode" != shell && -n "${GOTTY_COMMAND:-}" ]]; then
  config_error "Use GOTTY_COMMAND with GOTTY_MODE=shell, or unset GOTTY_COMMAND."
fi

case "$mode" in
  shell)
    title=Shell
    command=(/bin/bash -l)
    if [[ -n "${GOTTY_COMMAND:-}" ]]; then
      title=Terminal
      command=(/bin/bash -lc "$GOTTY_COMMAND")
    fi
    ;;
  tmux)
    title="Shared tmux"
    command=(tmux new-session -A -s gotty)
    ;;
  monitor)
    title="Container monitor"
    : "${GOTTY_PERMIT_WRITE:=false}"
    [[ "$GOTTY_PERMIT_WRITE" == false ]] || config_error "GOTTY_MODE=monitor is read-only. Unset GOTTY_PERMIT_WRITE."
    command=(tmux new-session -A -s monitor /usr/local/bin/gotty-monitor)
    ;;
  *) config_error "Set GOTTY_MODE to shell, tmux or monitor." ;;
esac

export GOTTY_PERMIT_WRITE="${GOTTY_PERMIT_WRITE:-true}"
check_bool GOTTY_PERMIT_WRITE "$GOTTY_PERMIT_WRITE"
check_bool GOTTY_TLS "${GOTTY_TLS-false}"
check_bool GOTTY_RANDOM_URL "${GOTTY_RANDOM_URL-false}"
check_bool GOTTY_RECONNECT "${GOTTY_RECONNECT-true}"
check_bool GOTTY_MOBILE_KEYS "${GOTTY_MOBILE_KEYS-true}"
check_bool GOTTY_CONFIRM_CLOSE "${GOTTY_CONFIRM_CLOSE-true}"
check_bool GOTTY_ONCE "${GOTTY_ONCE-false}"
check_count GOTTY_MAX_CONNECTION "${GOTTY_MAX_CONNECTION-0}"
check_count GOTTY_TIMEOUT "${GOTTY_TIMEOUT-0}"
port="${GOTTY_PORT-8080}"
[[ "$port" =~ ^[1-9][0-9]{0,4}$ && "$port" -le 65535 ]] || config_error "GOTTY_PORT must be between 1 and 65535."

path="${GOTTY_PATH:-/}"
path="/${path#/}"
path="${path%/}/"
[[ "$path" =~ ^/([a-zA-Z0-9._~-]+/)*$ && "$path" != */../* && "$path" != */./* ]] ||
  config_error "Use a URL path such as GOTTY_PATH=/terminal/."
if [[ "${GOTTY_RANDOM_URL:-false}" == true ]]; then
  [[ "$path" == / ]] || config_error "Set either GOTTY_PATH or GOTTY_RANDOM_URL, not both."
  length="${GOTTY_RANDOM_URL_LENGTH-8}"
  [[ "$length" =~ ^[1-9][0-9]{0,2}$ && "$length" -le 256 ]] || config_error "GOTTY_RANDOM_URL_LENGTH must be between 1 and 256."
fi
export GOTTY_PATH="$path"

if [[ -n "${GOTTY_CREDENTIAL_FILE:-}" ]]; then
  GOTTY_CREDENTIAL="$(read_secret_file "$GOTTY_CREDENTIAL_FILE")"
elif [[ -z "${GOTTY_CREDENTIAL:-}" ]]; then
  if [[ -n "${GOTTY_PASSWORD_FILE:-}" ]]; then
    GOTTY_PASSWORD="$(read_secret_file "$GOTTY_PASSWORD_FILE")"
  fi
  if [[ -n "${GOTTY_USER:-}" || -n "${GOTTY_PASSWORD:-}" ]]; then
    [[ -n "${GOTTY_USER:-}" && -n "${GOTTY_PASSWORD:-}" && "$GOTTY_USER" != *:* ]] ||
      config_error "Set both GOTTY_USER (without a colon) and GOTTY_PASSWORD."
    GOTTY_CREDENTIAL="${GOTTY_USER}:${GOTTY_PASSWORD}"
  fi
fi

if [[ -n "${GOTTY_CREDENTIAL:-}" ]]; then
  [[ -n "${GOTTY_CREDENTIAL%%:*}" && "$GOTTY_CREDENTIAL" == *:?* && "$GOTTY_CREDENTIAL" != *[[:cntrl:]]* ]] ||
    config_error "Expected a single user:password credential with both fields set."
  # GoTTY v1.11 cannot round-trip these characters through its browser client.
  if [[ "$GOTTY_CREDENTIAL" == *"'"* || "$GOTTY_CREDENTIAL" == *\\* ]]; then
    config_error "Use a username and password without apostrophes or backslashes."
  fi
  export GOTTY_CREDENTIAL
elif [[ "$GOTTY_PERMIT_WRITE" == true ]]; then
  config_error "A writable terminal requires GOTTY_USER and GOTTY_PASSWORD or GOTTY_CREDENTIAL. For a read-only demo, set GOTTY_MODE=monitor."
else
  unset GOTTY_CREDENTIAL
  echo "GoTTY: read-only, without Basic Auth. Publish only on loopback." >&2
fi
unset GOTTY_USER GOTTY_PASSWORD GOTTY_CREDENTIAL_FILE GOTTY_PASSWORD_FILE

view=read-only
if [[ "$GOTTY_PERMIT_WRITE" == true ]]; then view=interactive; fi
export GOTTY_INDEX="${GOTTY_INDEX-/usr/local/share/gotty/$view.html}"
export GOTTY_TITLE_FORMAT="${GOTTY_TITLE_FORMAT:-$title}"

# Let GoTTY consume the credential, but keep it out of argv and child shells.
exec "$GOTTY_BIN" /usr/bin/env -u GOTTY_CREDENTIAL "${command[@]}"
