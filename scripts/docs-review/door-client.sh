#!/usr/bin/env bash
# Asks a crew through its Moot's door (the discussion gateway) as the caller's own ServiceAccount
# token, which the door checks with a TokenReview and RBAC (`get` on the Crew). The routes are the
# door's: GET /api/v1/crews (each crew with its readiness), POST /api/v1/discussions/{crew} (queues
# a question, answers conversationId and requestedAt) and GET .../{conversationId}/stream (server-sent
# events; the synthesis event holds the answer and the done event ends the turn).
#   scripts/docs-review/door-client.sh ready          exit 0 the crew is Ready; 1 it is not (the reason on stdout)
#   scripts/docs-review/door-client.sh ask < QUESTION exit 0 the answer on stdout; 1 no usable answer (the reason on stderr)
# Env: DOCS_REVIEW_URL (the door's address, required), DOCS_REVIEW_CREW (default docs-review),
#   DOCS_REVIEW_TOKEN_FILE (default the pod's ServiceAccount token), DOCS_REVIEW_INSECURE=1 (skip TLS
#   verification: in-cluster clients do, as the nodes and Flux do for Harbor) or DOCS_REVIEW_CA (a CA
#   bundle file), DOCS_REVIEW_ASK_LIMIT (seconds, a safety net for one turn, default 3600).
# The turn ends on the done event, never on a timer; the limit only stops a stream that never ends.
# Exit: 2 usage or configuration.
set -euo pipefail

url="${DOCS_REVIEW_URL:-}"
crew="${DOCS_REVIEW_CREW:-docs-review}"
token_file="${DOCS_REVIEW_TOKEN_FILE:-/var/run/secrets/kubernetes.io/serviceaccount/token}"
limit="${DOCS_REVIEW_ASK_LIMIT:-3600}"
mode="${1:-}"

[[ "$mode" == ready || "$mode" == ask ]] || { echo "usage: door-client.sh ready | ask < QUESTION" >&2; exit 2; }
[[ -n "$url" ]] || { echo "door-client: DOCS_REVIEW_URL is not set" >&2; exit 2; }
[[ -r "$token_file" ]] || { echo "door-client: no ServiceAccount token at ${token_file}" >&2; exit 2; }
url="${url%/}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
err="${work}/err"
# The token goes to curl in a file, never on a command line another process could list.
(umask 077 && printf 'Authorization: Bearer %s\n' "$(tr -d '\n' <"$token_file")" >"$work/auth")

# call CURL_ARGS...: curl with the credential and the TLS choice.
call() {
  local -a tls=()
  [[ "${DOCS_REVIEW_INSECURE:-}" != 1 ]] || tls=(-k)
  [[ -z "${DOCS_REVIEW_CA:-}" ]] || tls=(--cacert "$DOCS_REVIEW_CA")
  curl -sS "${tls[@]}" -H "@${work}/auth" "$@"
}

# ready: the crew is listed for this caller and says Ready. A door that cannot be reached, refuses the
# caller, or lists no such crew is "not ready", with the reason.
ready() {
  local code
  code="$(call -w '%{http_code}' -o "$work/crews" --max-time 30 "${url}/api/v1/crews" 2>"$err")" || { echo "the door could not be reached: $(head -c 200 "$err")"; return 1; }
  [[ "$code" == 200 ]] || { echo "the door answered HTTP ${code} to the crew list"; return 1; }
  case "$(jq -r --arg c "$crew" '[.crews[]? | select(.name == $c)] | if length == 0 then "absent" elif .[0].ready == true then "ready" else "notready" end' "$work/crews" 2>/dev/null || echo unreadable)" in
    ready) return 0 ;;
    absent) echo "the door lists no crew ${crew} for this caller (not deployed, or no get on it)"; return 1 ;;
    notready) echo "the crew ${crew} is not Ready"; return 1 ;;
    *) echo "the door's crew list could not be read"; return 1 ;;
  esac
}

# queue MESSAGE: posts the question and sets conversation and since.
queue() {
  local code
  jq -n --arg m "$1" '{message: $m, incognito: true}' >"$work/post"
  code="$(call -w '%{http_code}' -o "$work/queued" --max-time 60 -X POST -H 'Content-Type: application/json' --data-binary "@${work}/post" "${url}/api/v1/discussions/${crew}" 2>"$err")" || { echo "the question was not queued: $(head -c 200 "$err")" >&2; return 1; }
  [[ "$code" == 200 ]] || { echo "the door answered HTTP ${code} to the question" >&2; return 1; }
  conversation="$(jq -r '.conversationId // empty' "$work/queued" 2>/dev/null)"
  since="$(jq -r '.requestedAt // empty | @uri' "$work/queued" 2>/dev/null)"
  [[ -n "$conversation" ]] || { echo "the door's reply names no conversation" >&2; return 1; }
}

# read_stream: follows the turn's events; the last synthesis content is the answer, a done event ends it.
read_stream() {
  local line json type outcome="" answer=""
  while IFS= read -r line; do
    [[ "$line" == data:* ]] || continue
    json="${line#data:}"
    type="$(jq -r '.type? // empty' <<<"$json" 2>/dev/null || true)"
    case "$type" in
      synthesis) answer="$(jq -r '.content // empty' <<<"$json")" ;;
      error) outcome="error: $(jq -r '.content // .message // "no detail"' <<<"$json" | head -c 200)"; break ;;
      done) outcome="$(jq -r '.outcome // "done"' <<<"$json")"; break ;;
    esac
  done
  printf '%s' "$answer" >"$work/answer"
  printf '%s' "$outcome" >"$work/outcome"
}

ask() {
  local conversation="" since="" outcome answer
  queue "$(cat)" || return 1
  call -N --max-time "$limit" "${url}/api/v1/discussions/${crew}/${conversation}/stream?since=${since}" 2>/dev/null | read_stream || true
  outcome="$(cat "$work/outcome" 2>/dev/null || true)"
  answer="$(cat "$work/answer" 2>/dev/null || true)"
  case "$outcome" in
    error:*) echo "the crew reported an ${outcome}" >&2; return 1 ;;
    stopped | cancelled) echo "the turn ended ${outcome}" >&2; return 1 ;;
  esac
  [[ -n "${answer//[[:space:]]/}" ]] || { echo "the stream ended with no answer" >&2; return 1; }
  printf '%s\n' "$answer"
}

"$mode"
