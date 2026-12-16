#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
work="$PWD/.launch-test-$$"
mkdir -m 700 "$work"
trap 'rm -f "$work/docker"; rmdir "$work"' EXIT

cat > "$work/docker" <<'EOF'
#!/bin/sh
set -eu
if [ -n "${DOCKER_FAIL:-}" ]; then
  echo 'Docker failed' >&2
  exit 125
fi
case "$*" in
  info|'buildx version') exit 0 ;;
  'compose version') exit 1 ;;
  *GOTTY_MODE=monitor*)
    [ -z "${GOTTY_USER:-}${GOTTY_PASSWORD:-}${GOTTY_CREDENTIAL:-}${GOTTY_COMMAND:-}" ] ;;
  *GOTTY_MODE=shell*)
    [ "$GOTTY_USER" = private-user ]
    [ "$GOTTY_PASSWORD" = 'private password' ]
    [ "$GOTTY_COMMAND" = 'echo "private command"' ] ;;
  *GOTTY_MODE=tmux*)
    [ "$GOTTY_USER" = gotty ]
    [ "$GOTTY_PASSWORD" = 'private password' ] ;;
  *) exit 1 ;;
esac
printf 'docker %s\n' "$*"
EOF
chmod 700 "$work/docker"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

launch() {
  local mode=$1
  shift
  env -i PATH="$work" "$@" "$BASH" scripts/launch.sh "$mode" gotty-docker:local </dev/null 2>&1
}

expect_error() {
  local expected=$1 message=$2 rc=0 output
  shift 2
  output=$(launch "$@") || rc=$?
  [[ $rc == "$expected" && $output == *"$message"* ]] || fail "$1: expected $message (exit $expected)"
}

login=(GOTTY_USER=private-user 'GOTTY_PASSWORD=private password' 'GOTTY_COMMAND=echo "private command"')
out=$(launch demo "${login[@]}" GOTTY_CREDENTIAL=private:credential) || fail 'demo inherited credentials'
[[ $out == *'docker run '* && $out == *' --rm '* && $out == *' --init '* &&
   $out == *' --pull=never '* && $out == *' gotty-docker:local' &&
   $out == *'127.0.0.1:8989:8080'* && $out == *'http://127.0.0.1:8989/'* && $out == *'Ctrl+C'* &&
   $out == *'GOTTY_MODE=monitor'* && $out != *private* && $out != *GOTTY_PASSWORD* &&
   $out != *GOTTY_USER* && $out != *GOTTY_COMMAND* && $out != *GOTTY_CREDENTIAL* ]] || fail 'demo isolation'

out=$(launch shell "${login[@]}" GOTTY_HOST_PORT=65535) || fail 'shell changed login or command'
[[ $out == *'127.0.0.1:65535:8080'* && $out == *' --env GOTTY_USER '* &&
   $out == *' --env GOTTY_PASSWORD '* && $out == *' --env GOTTY_COMMAND '* &&
   $out != *private* ]] || fail 'shell must pass values only by environment'

out=$(launch tmux 'GOTTY_PASSWORD=private password' GOTTY_COMMAND=private GOTTY_HOST_PORT=00089) || fail 'tmux login'
[[ $out == *'127.0.0.1:89:8080'* && $out == *GOTTY_MODE=tmux* &&
   $out != *GOTTY_COMMAND* && $out != *private* ]] || fail 'tmux command isolation or decimal port'

for port in '' 0 65536 99999999999999999999 '0.0.0.0:8989' '8989/udp' '8+9'; do
  expect_error 64 GOTTY_HOST_PORT demo GOTTY_HOST_PORT="$port"
done
expect_error 64 GOTTY_PASSWORD shell
expect_error 64 GOTTY_PASSWORD tmux
expect_error 125 'Docker failed' demo DOCKER_FAIL=1
expect_error 125 'Docker failed' doctor DOCKER_FAIL=1
out=$(launch doctor) && [[ $out == *optional* ]] || fail 'doctor should work without Compose'
printf 'All launch.sh tests passed.\n'
