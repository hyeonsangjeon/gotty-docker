#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -f "$work/server" "$work/password" "$work/credential"; rmdir "$work"' EXIT

cat > "$work/server" <<'MOCK'
#!/usr/bin/env bash
set -eu
[[ -z "${GOTTY_PASSWORD:-}${GOTTY_PASSWORD_FILE:-}${GOTTY_CREDENTIAL_FILE:-}" ]]
printf 'auth=%s\n' "${GOTTY_CREDENTIAL:-}"
printf 'write=%s\nindex=%s\npath=%s\n' "$GOTTY_PERMIT_WRITE" "$GOTTY_INDEX" "$GOTTY_PATH"
printf 'arg=<%s>\n' "$@"
MOCK
chmod +x "$work/server"

run_case() {
  env -i PATH="$PATH" GOTTY_BIN="$work/server" "$@" bash "$root/run_gotty.sh"
}

expect() {
  if ! grep -Fqx -- "$1" <<< "$result"; then
    printf 'Expected <%s> in:\n%s\n' "$1" "$result" >&2
    exit 1
  fi
}

reject() {
  local expected="$1" code=0 error
  shift
  error="$(run_case "$@" 2>&1)" || code=$?
  if [[ "$code" != 64 || "$error" != *"$expected"* ]]; then
    printf 'Expected exit 64 mentioning %s, got %s: %s\n' "$expected" "$code" "$error" >&2
    exit 1
  fi
}

for ending in '' $'\n' $'\r' $'\r\n'; do
  printf '  spaced secret  %s' "$ending" > "$work/password"
  result="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="$work/password")"
  expect 'auth=gotty:  spaced secret  '
  expect 'write=true'
  expect 'index=/usr/local/share/gotty/interactive.html'
  printf 'alice:p@ss:word%s' "$ending" > "$work/credential"
  result="$(run_case GOTTY_USER=ignored GOTTY_PASSWORD=ignored GOTTY_CREDENTIAL=also:ignored GOTTY_CREDENTIAL_FILE="$work/credential")"
  expect 'auth=alice:p@ss:word'
  [[ "$result" != *'arg=<alice:p@ss:word>'* ]]
done

for empty in '' $'\r\n'; do
  printf '%s' "$empty" > "$work/password"
  reject 'Secret file is empty' GOTTY_USER=gotty GOTTY_PASSWORD_FILE="$work/password"
done
printf 'first\nsecond' > "$work/password"
reject 'one line' GOTTY_USER=gotty GOTTY_PASSWORD_FILE="$work/password"
reject 'Cannot read' GOTTY_CREDENTIAL_FILE="$work/missing"
reject 'GOTTY_PASSWORD' GOTTY_USER=gotty GOTTY_PASSWORD=
reject 'GOTTY_USER' GOTTY_PASSWORD=unpaired
reject 'GOTTY_USER' GOTTY_USER=bad:name GOTTY_PASSWORD=sample
for malformed in username :password 'user:' $'user:one\ntwo'; do
  reject 'user:password' GOTTY_CREDENTIAL="$malformed"
done
reject 'apostrophes' GOTTY_USER=gotty "GOTTY_PASSWORD=can't"
reject 'backslashes' 'GOTTY_CREDENTIAL=user:a\b'

reject 'writable'
reject 'writable' GOTTY_MODE=tmux
reject 'GOTTY_MODE' GOTTY_MODE=unknown
reject 'GOTTY_COMMAND' GOTTY_MODE=tmux GOTTY_COMMAND=top
reject 'GOTTY_COMMAND' GOTTY_MODE=monitor GOTTY_COMMAND=top
reject 'read-only' GOTTY_MODE=monitor GOTTY_PERMIT_WRITE=true
reject 'GOTTY_PERMIT_WRITE' GOTTY_PERMIT_WRITE=flase
reject 'GOTTY_PORT' GOTTY_PORT=65536
reject 'GOTTY_PORT' GOTTY_PORT=0
reject 'GOTTY_TLS' GOTTY_TLS=yes
reject 'GOTTY_MAX_CONNECTION' GOTTY_MAX_CONNECTION=-2
reject 'GOTTY_TIMEOUT' GOTTY_TIMEOUT=30s
reject 'GOTTY_PATH' GOTTY_PATH=/lab/../
reject 'GOTTY_PATH' GOTTY_PATH=/lab/ GOTTY_RANDOM_URL=true
reject 'GOTTY_RANDOM_URL_LENGTH' GOTTY_RANDOM_URL=true GOTTY_RANDOM_URL_LENGTH=-1

result="$(run_case GOTTY_MODE=monitor GOTTY_PATH=live/container)"
expect 'write=false'
expect 'auth='
expect 'index=/usr/local/share/gotty/read-only.html'
expect 'arg=</usr/local/bin/gotty-monitor>'
expect 'path=/live/container/'

result="$(run_case GOTTY_MODE=tmux GOTTY_CREDENTIAL=alice:sample GOTTY_INDEX=/custom/index.html)"
expect 'index=/custom/index.html'
expect 'arg=<tmux>'
expect 'arg=<-A>'
expect 'arg=<gotty>'

result="$(run_case GOTTY_PERMIT_WRITE=false GOTTY_COMMAND='top -d 2' GOTTY_INDEX=)"
expect 'write=false'
expect 'index='
expect 'arg=<top -d 2>'
echo 'Entrypoint: credentials, modes, command arguments and validation passed.'
