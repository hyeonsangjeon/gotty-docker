#!/usr/bin/env bash
set -euo pipefail

image="${1:?Usage: bash tests/smoke.sh IMAGE}"
work="$(mktemp -d)"
cid=""

stop() {
  if [[ -n "$cid" ]]; then
    docker rm -f "$cid" >/dev/null
    cid=""
  fi
}

cleanup() {
  stop
  rm -f "$work/body" "$work/key" "$work/cert" "$work/credential"
  rmdir "$work"
}
trap cleanup EXIT

start() {
  stop
  cid="$(docker run --pull=never -d --init -p 127.0.0.1::8080 \
    --health-interval=1s --health-start-period=0s "$@" "$image")"
  local state
  for ((i = 0; i < 25; i++)); do
    state="$(docker inspect -f '{{.State.Status}} {{.State.Health.Status}}' "$cid")"
    case "$state" in
      "running healthy") host="$(docker port "$cid" 8080/tcp)"; return ;;
      "running starting") sleep 1 ;;
      *) break ;;
    esac
  done
  echo "Container did not become healthy: $state" >&2
  docker logs "$cid" >&2
  docker inspect -f '{{range .State.Health.Log}}{{.Output}}{{end}}' "$cid" >&2
  exit 1
}

request() {
  local expected="$1" url="$2" code
  shift 2
  code="$(curl --noproxy '*' --max-time 5 -sS -o "$work/body" -w '%{http_code}' "$@" "$url")"
  if [[ "$code" != "$expected" ]]; then
    echo "Expected HTTP $expected, received $code from $url" >&2
    exit 1
  fi
}

code=0
docker run --pull=never --rm --network none "$image" timeout 5 /usr/local/bin/run_gotty.sh >"$work/body" 2>&1 || code=$?
if [[ "$code" != 64 ]] || ! grep -q 'writable' "$work/body"; then
  echo "A writable terminal without credentials should exit 64, got $code" >&2
  exit 1
fi

GOTTY_PASSWORD="$(openssl rand -hex 20)"
export GOTTY_PASSWORD
start -e GOTTY_USER=gotty -e GOTTY_PASSWORD
request 401 "http://$host/"
request 200 "http://$host/" -u "gotty:$GOTTY_PASSWORD"
grep -q 'data-write="true"' "$work/body"
request 200 "http://$host/config.js" -u "gotty:$GOTTY_PASSWORD"
grep -q 'gotty_mobile_keys = true' "$work/body"
echo 'Shell: authentication required, signed-in page and mobile input enabled.'

start -e GOTTY_MODE=monitor -e GOTTY_PATH=lab/terminal
request 404 "http://$host/"
request 200 "http://$host/lab/terminal/"
grep -q 'data-write="false"' "$work/body"
request 200 "http://$host/lab/terminal/config.js"
grep -q 'gotty_mobile_keys = false' "$work/body"
request 200 "http://$host/lab/terminal/js/gotty.js"
echo 'Monitor: read-only controls and frontend served at a nested path.'

start -e GOTTY_MODE=monitor -e GOTTY_RANDOM_URL=true
request 404 "http://$host/"
path="$(docker logs "$cid" 2>&1 | sed -n 's#.*http://127\.0\.0\.1:8080\(/[^/]*/\)$#\1#p')"
[[ -n "$path" ]]
request 200 "http://$host$path"
grep -q 'data-write="false"' "$work/body"
echo 'Random URL: root is unmapped, generated path serves the terminal.'

umask 077
printf 'gotty:%s' "$GOTTY_PASSWORD" > "$work/credential"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
  -subj /CN=localhost -days 1 -keyout "$work/key" -out "$work/cert"
start -e GOTTY_MODE=tmux -e GOTTY_TLS=true -e GOTTY_TLS_CRT=/test/cert \
  -e GOTTY_TLS_KEY=/test/key -e GOTTY_CREDENTIAL_FILE=/test/credential \
  --mount "type=bind,src=$work,dst=/test,readonly"
request 401 "https://$host/" -k
request 200 "https://$host/" -k -u "gotty:$GOTTY_PASSWORD"
grep -q 'data-write="true"' "$work/body"
echo 'Shared tmux: TLS, file-based credentials and authenticated page passed.'
