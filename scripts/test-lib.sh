#!/usr/bin/env bash
# Sourced by the documentation check tests: expect_status NAME WANT CMD... runs the command
# with its output kept, compares the exit status, and counts failures; finish exits 1 when
# any expectation failed.

failures=0

expect_status() {
  local name="$1" want="$2" got=0 out
  shift 2
  out="$("$@" 2>&1)" || got=$?
  if ((got != want)); then
    echo "FAIL ${name}: exit ${got}, want ${want}"
    printf '  %s\n' "${out//$'\n'/$'\n  '}"
    failures=$((failures + 1))
  else
    echo "ok   ${name}"
  fi
}

finish() {
  if ((failures > 0)); then
    echo "${failures} test(s) failed" >&2
    exit 1
  fi
}

# Local stub servers (python3 -m http.server on localhost) for the tests that need HTTP. Nothing
# reaches the network. A test that starts one sets `trap 'stop_stubs' EXIT` (or calls stop_stubs
# from its own trap): the servers are stopped there, never left behind.
stub_pids=()

# serve_dir DIR VAR [SCRIPT]: serves DIR on a free localhost port and sets VAR to http://127.0.0.1:PORT
# once the server reports that it listens (the 100 x 0.1 s loop is only the safety net).
serve_dir() {
  local dir="$1" var="$2" log port="" _
  local -a server=(-m http.server 0 --bind 127.0.0.1)
  # An optional third argument is a Python script that prints the same "port N" line.
  [[ -z "${3:-}" ]] || server=("$3")
  log="$(mktemp)"
  (cd "$dir" && exec python3 -u "${server[@]}" >"$log" 2>&1) &
  stub_pids+=("$!")
  for _ in {1..100}; do
    port="$(sed -n 's/.* port \([0-9][0-9]*\).*/\1/p' "$log")"
    [[ -z "$port" ]] || break
    sleep 0.1
  done
  rm -f "$log"
  [[ -n "$port" ]] || { echo "serve_dir: the stub server for $dir did not start" >&2; return 1; }
  printf -v "$var" '%s' "http://127.0.0.1:${port}"
}

stop_stubs() {
  [[ ${#stub_pids[@]} -eq 0 ]] || kill "${stub_pids[@]}" 2>/dev/null || true
}

# need_tool NAME CMD...: true when the command runs (the tool is installed). Where it is not, the
# test is skipped on a developer host and fails in CI (CI is set), as verify-serve does.
need_tool() {
  local name="$1"
  shift
  "$@" >/dev/null 2>&1 && return 0
  if [[ -n "${CI:-}" ]]; then
    echo "FAIL ${name} is required in CI and is not available"
    exit 1
  fi
  echo "skip ${name} is not available on this host (required in CI)"
  return 1
}
