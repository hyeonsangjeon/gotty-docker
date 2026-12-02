#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN_GOTTY="${ROOT_DIR}/run_gotty.sh"

WORK_DIR="${ROOT_DIR}/.run-gotty-test-$$"
mkdir -p "$WORK_DIR"
trap 'rm -rf "$WORK_DIR"' EXIT

MOCK_GOTTY="${WORK_DIR}/mock_gotty.sh"
cat > "$MOCK_GOTTY" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
for arg in "$@"; do
  printf '%s\n' "$arg"
done
EOF
chmod 0755 "$MOCK_GOTTY"

failures=0

fail() {
  echo "FAIL: $*" >&2
  failures=$((failures + 1))
}

assert_eq() {
  local name="$1"
  local expected="$2"
  local actual="$3"
  if [[ "$expected" != "$actual" ]]; then
    fail "${name}: expected [${expected}], got [${actual}]"
  else
    echo "PASS: ${name}"
  fi
}

run_case() {
  if [[ $# -gt 0 ]]; then
    env -i \
      PATH="$PATH" \
      GOTTY_BIN="$MOCK_GOTTY" \
      "$@" \
      bash "$RUN_GOTTY"
  else
    env -i \
      PATH="$PATH" \
      GOTTY_BIN="$MOCK_GOTTY" \
      bash "$RUN_GOTTY"
  fi
}

# 1. GOTTY_PASSWORD_FILE without trailing newline (EOF regression test)
printf '%s' 'secret-no-newline' > "${WORK_DIR}/pw_no_nl"
out="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/pw_no_nl")"
expected="$(printf '%s\n' '--credential' 'gotty:secret-no-newline' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_PASSWORD_FILE without trailing newline" "$expected" "$out"

# 2. GOTTY_CREDENTIAL_FILE without trailing newline (including colon in password)
printf '%s' 'alice:p@ss:word' > "${WORK_DIR}/cred_no_nl"
out="$(run_case GOTTY_CREDENTIAL_FILE="${WORK_DIR}/cred_no_nl")"
expected="$(printf '%s\n' '--credential' 'alice:p@ss:word' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_CREDENTIAL_FILE without trailing newline" "$expected" "$out"

# 3. GOTTY_PASSWORD_FILE with CRLF line ending
printf 'win-secret\r\n' > "${WORK_DIR}/pw_crlf"
out="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/pw_crlf")"
expected="$(printf '%s\n' '--credential' 'gotty:win-secret' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_PASSWORD_FILE with CRLF" "$expected" "$out"

# 4. GOTTY_CREDENTIAL_FILE with trailing CR and no LF
printf 'bob:cr-only\r' > "${WORK_DIR}/cred_cr"
out="$(run_case GOTTY_CREDENTIAL_FILE="${WORK_DIR}/cred_cr")"
expected="$(printf '%s\n' '--credential' 'bob:cr-only' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_CREDENTIAL_FILE with trailing CR only" "$expected" "$out"

# 5. GOTTY_PASSWORD_FILE with standard LF ending
printf 'unix-secret\n' > "${WORK_DIR}/pw_lf"
out="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/pw_lf")"
expected="$(printf '%s\n' '--credential' 'gotty:unix-secret' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_PASSWORD_FILE with LF" "$expected" "$out"

# 6. Secret file with leading and trailing spaces preserved
printf '%s' '  spaced secret  ' > "${WORK_DIR}/pw_spaces"
out="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/pw_spaces")"
expected="$(printf '%s\n' '--credential' 'gotty:  spaced secret  ' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_PASSWORD_FILE preserves leading/trailing spaces" "$expected" "$out"

# 7. GOTTY_CREDENTIAL_FILE takes precedence over GOTTY_USER / GOTTY_PASSWORD
out="$(run_case GOTTY_USER=cockpit GOTTY_PASSWORD=ignored GOTTY_CREDENTIAL_FILE="${WORK_DIR}/cred_no_nl")"
expected="$(printf '%s\n' '--credential' 'alice:p@ss:word' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "GOTTY_CREDENTIAL_FILE overrides GOTTY_USER/GOTTY_PASSWORD" "$expected" "$out"

# 8. Custom GOTTY_COMMAND forwarded verbatim
out="$(run_case GOTTY_USER=cockpit GOTTY_PASSWORD=secret GOTTY_COMMAND='tmux new-session -A -s agent-cockpit')"
expected="$(printf '%s\n' '--credential' 'cockpit:secret' '/bin/bash' '-lc' 'tmux new-session -A -s agent-cockpit')"
assert_eq "Custom GOTTY_COMMAND forwarding" "$expected" "$out"

# 9. Empty secret file (0 bytes) exits 64
: > "${WORK_DIR}/empty_secret"
rc=0
err="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/empty_secret" 2>&1 >/dev/null)" || rc=$?
assert_eq "Empty secret file exit code" "64" "$rc"
if [[ "$err" != *"Secret file is empty"* ]]; then
  fail "Empty secret file stderr message: got [${err}]"
else
  echo "PASS: Empty secret file stderr message"
fi

# 10. CRLF-only secret file exits 64
printf '\r\n' > "${WORK_DIR}/crlf_only"
rc=0
err="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/crlf_only" 2>&1 >/dev/null)" || rc=$?
assert_eq "CRLF-only secret file exit code" "64" "$rc"

# 11. Missing secret file exits 64
rc=0
err="$(run_case GOTTY_USER=gotty GOTTY_PASSWORD_FILE="${WORK_DIR}/does-not-exist" 2>&1 >/dev/null)" || rc=$?
assert_eq "Missing secret file exit code" "64" "$rc"

# 12. GOTTY_USER set with empty GOTTY_PASSWORD fails closed (exit 64)
rc=0
err="$(run_case GOTTY_USER=cockpit GOTTY_PASSWORD="" 2>&1 >/dev/null)" || rc=$?
assert_eq "GOTTY_USER without GOTTY_PASSWORD fails closed" "64" "$rc"

# 13. No auth warns on stderr and starts without --credential
err_file="${WORK_DIR}/no_auth.err"
out="$(run_case 2>"$err_file")"
expected="$(printf '%s\n' '/bin/bash' '-lc' '/bin/bash -l')"
assert_eq "No auth omits --credential" "$expected" "$out"
if grep -q "Warning: GoTTY is starting without Basic Auth" "$err_file"; then
  echo "PASS: No auth prints warning"
else
  fail "No auth missing warning on stderr"
fi

if [[ "$failures" -ne 0 ]]; then
  echo "${failures} test(s) failed." >&2
  exit 1
fi

echo "All run_gotty.sh regression tests passed."
