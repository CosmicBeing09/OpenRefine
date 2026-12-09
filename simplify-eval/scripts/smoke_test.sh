#!/usr/bin/env bash
#
# OpenRefine smoke test
# ---------------------
# Builds this checkout, starts a throwaway OpenRefine server, exercises the core
# HTTP API (create project -> read rows -> GREL transform -> export CSV ->
# delete project), then stops the server.
#
# Your real OpenRefine workspace is never touched: the server gets a temporary
# data directory that is deleted when the script exits.
#
# Usage (from the OpenRefine folder):
#   bash target/smoke/smoke_test.sh [--skip-build] [--keep-running] [--port N]
#
#   --skip-build     reuse the existing build instead of running ./refine build
#   --keep-running   leave the server up at the end (with the test project) so you
#                    can open it in a browser; press Ctrl+C to stop it
#   --port N         port to listen on (default 3333)
#
# Logs: target/smoke/run-<timestamp>/ (summary.txt, build.log, server.log,
# responses/). The latest summary is also copied to target/smoke/latest-summary.txt.

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${OPENREFINE_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
PORT=3333
SKIP_BUILD=0
KEEP_RUNNING=0

while [ $# -gt 0 ]; do
  case "$1" in
    --skip-build) SKIP_BUILD=1 ;;
    --keep-running) KEEP_RUNNING=1 ;;
    --port) shift; PORT="${1:-}" ;;
    -h|--help) sed -n '2,23p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
  shift
done
case "$PORT" in ''|*[!0-9]*) echo "--port needs a number" >&2; exit 2 ;; esac

BASE="http://127.0.0.1:$PORT"
RUN_DIR="$SCRIPT_DIR/run-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN_DIR/responses"
SUMMARY="$RUN_DIR/summary.txt"
: > "$SUMMARY"

PASS=0; FAIL=0; WARN=0
SERVER_PID=""; DATA_DIR=""; PROJECT=""; TOKEN=""

if [ -t 1 ]; then
  G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; B=$'\033[1m'; N=$'\033[0m'
else
  G=""; R=""; Y=""; B=""; N=""
fi

# ---- output helpers (colour on screen, plain text in summary.txt) -----------
step() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; printf '\n== %s ==\n' "$*" >> "$SUMMARY"; }
pass() { PASS=$((PASS + 1)); printf '  %sPASS%s  %s\n' "$G" "$N" "$*"; printf '  PASS  %s\n' "$*" >> "$SUMMARY"; }
fail() { FAIL=$((FAIL + 1)); printf '  %sFAIL%s  %s\n' "$R" "$N" "$*"; printf '  FAIL  %s\n' "$*" >> "$SUMMARY"; }
warn() { WARN=$((WARN + 1)); printf '  %sWARN%s  %s\n' "$Y" "$N" "$*"; printf '  WARN  %s\n' "$*" >> "$SUMMARY"; }
info() { printf '        %s\n' "$*" | tee -a "$SUMMARY"; }
show_tail() { tail -n "${2:-25}" "$1" 2>/dev/null | sed 's/^/        | /' | tee -a "$SUMMARY"; }

cleanup() {
  if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      kill -0 "$SERVER_PID" 2>/dev/null || break
      sleep 1
    done
    kill -9 "$SERVER_PID" 2>/dev/null
  fi
  if [ -n "$DATA_DIR" ]; then rm -rf "$DATA_DIR"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

finish() {
  step "Summary"
  info "$PASS passed, $FAIL failed, $WARN warnings"
  info "Logs: $RUN_DIR"
  cp "$SUMMARY" "$SCRIPT_DIR/latest-summary.txt" 2>/dev/null
  if [ "$FAIL" -eq 0 ]; then
    printf '\n%s%sSMOKE TEST PASSED%s\n' "$G" "$B" "$N"
  else
    printf '\n%s%sSMOKE TEST FAILED%s\n' "$R" "$B" "$N"
  fi
  if [ "$KEEP_RUNNING" -eq 1 ] && [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    printf '\nServer still running at %s (throwaway data). Press Ctrl+C to stop it.\n' "$BASE"
    wait "$SERVER_PID"
  fi
  [ "$FAIL" -eq 0 ] && exit 0
  exit 1
}

# call <name> <curl args...>: saves body/headers under responses/, sets HTTP_CODE and BODY
call() {
  local name="$1"; shift
  BODY="$RUN_DIR/responses/$name.body"
  HTTP_CODE="$(curl -sS --globoff --max-time 60 \
      -D "$RUN_DIR/responses/$name.headers" -o "$BODY" -w '%{http_code}' "$@" \
      2>>"$RUN_DIR/responses/curl-errors.log" || true)"
}
json_str() { sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$2" | head -n 1; }
json_num() { grep -o "\"$1\"[[:space:]]*:[[:space:]]*[0-9]*" "$2" | head -n 1 | grep -o '[0-9]*$'; }

# ============================================================================
step "Preflight"
if [ ! -x "$REPO/refine" ] || [ ! -f "$REPO/pom.xml" ]; then
  fail "No OpenRefine checkout found at $REPO (set OPENREFINE_DIR=/path/to/OpenRefine)"
  finish
fi
cd "$REPO" || { fail "Cannot cd to $REPO"; finish; }
info "Repo:   $REPO"
info "Commit: $(git rev-parse --short HEAD 2>/dev/null || echo unknown)"

# Java 21+ (OpenRefine's minimum)
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then
  jh="$(/usr/libexec/java_home -v 21+ 2>/dev/null || true)"
  if [ -n "$jh" ]; then export JAVA_HOME="$jh"; fi
fi
if [ -n "${JAVA_HOME:-}" ]; then JAVA="$JAVA_HOME/bin/java"; else JAVA="$(command -v java || true)"; fi
JAVA_VER=""
if [ -n "$JAVA" ] && [ -x "$JAVA" ]; then
  JAVA_VER="$("$JAVA" -version 2>&1 | awk -F'"' '/version/ {print $2; exit}')"
fi
JAVA_MAJOR="${JAVA_VER%%.*}"
case "$JAVA_MAJOR" in ''|*[!0-9]*) JAVA_MAJOR=0 ;; esac
if [ "$JAVA_MAJOR" -ge 21 ]; then
  pass "Java $JAVA_VER ($JAVA)"
else
  fail "Need JDK 21 or newer (found: ${JAVA_VER:-none}). Install one, e.g. 'brew install --cask temurin@21', or set JAVA_HOME"
  finish
fi

# Maven (PATH, MAVEN_HOME/M2_HOME, or the Maven 3.9 that the Maven wrapper cached in ~/.m2)
for v in MAVEN_HOME M2_HOME; do
  eval "val=\${$v:-}"
  if [ -n "$val" ] && [ ! -x "$val/bin/mvn" ]; then unset "$v"; fi
done
MVN=""
if [ -n "${MAVEN_HOME:-}" ]; then MVN="$MAVEN_HOME/bin/mvn"
elif [ -n "${M2_HOME:-}" ]; then MVN="$M2_HOME/bin/mvn"
elif command -v mvn >/dev/null 2>&1; then MVN="$(command -v mvn)"
else
  MVN="$(ls -d "$HOME"/.m2/wrapper/dists/apache-maven-3.9*/*/apache-maven-3.9*/bin/mvn 2>/dev/null | sort | tail -n 1)"
  if [ -n "$MVN" ] && [ -x "$MVN" ]; then
    MAVEN_HOME="$(cd "$(dirname "$MVN")/.." && pwd)"; export MAVEN_HOME
  fi
fi
if [ -n "$MVN" ] && [ -x "$MVN" ]; then
  pass "$("$MVN" -v 2>/dev/null | grep -m1 'Apache Maven' | sed 's/ (.*//') ($MVN)"
elif [ "$SKIP_BUILD" -eq 0 ]; then
  fail "Maven not found. Install it with 'brew install maven' (or set MAVEN_HOME)"
  finish
else
  warn "Maven not found (OK only if the build is already complete)"
fi

# Node/npm (./refine build runs 'npm install' for the web frontend)
if command -v npm >/dev/null 2>&1; then
  NODE_VER="$(node --version 2>/dev/null)"
  pass "Node ${NODE_VER:-?} / npm $(npm --version 2>/dev/null)"
  nm="${NODE_VER#v}"; nm="${nm%%.*}"
  case "$nm" in ''|*[!0-9]*) nm=0 ;; esac
  if [ "$nm" -lt 24 ]; then warn "package.json asks for Node 24+; older versions usually still work for this build"; fi
elif [ "$SKIP_BUILD" -eq 0 ]; then
  fail "npm not found (needed to fetch frontend libraries). Install Node, e.g. 'brew install node'"
  finish
fi

command -v curl >/dev/null 2>&1 || { fail "curl not found"; finish; }

if curl -s -o /dev/null --max-time 3 "$BASE/"; then
  fail "Something is already listening on port $PORT (OpenRefine already running?). Stop it or pass --port 3334"
  finish
fi
pass "Port $PORT is free"

# ============================================================================
if [ "$SKIP_BUILD" -eq 0 ]; then
  step "Build (./refine build); the first run can take several minutes"
  t0=$(date +%s)
  if ./refine build > "$RUN_DIR/build.log" 2>&1; then
    pass "Build succeeded in $(( $(date +%s) - t0 ))s"
  else
    fail "Build failed after $(( $(date +%s) - t0 ))s; last lines of build.log:"
    show_tail "$RUN_DIR/build.log" 30
    finish
  fi
  if grep -E -q 'npm ERR!|npm error' "$RUN_DIR/build.log"; then
    warn "npm reported errors while fetching frontend libraries (see build.log)"
  fi
else
  step "Build skipped (--skip-build)"
fi
if [ -d server/classes ] || compgen -G "server/target/lib/*openrefine*" >/dev/null; then
  pass "Compiled server classes present"
else
  warn "server/classes not found; './refine run' will try to build first"
fi

# ============================================================================
step "Start server at $BASE (throwaway data directory)"
DATA_DIR="$(mktemp -d "${TMPDIR:-/tmp}/openrefine-smoke-data.XXXXXX")"
info "Data dir: $DATA_DIR"
./refine -p "$PORT" -i 127.0.0.1 -d "$DATA_DIR" -x refine.headless=true run > "$RUN_DIR/server.log" 2>&1 &
SERVER_PID=$!

t0=$(date +%s); READY=0
while [ $(( $(date +%s) - t0 )) -lt 240 ]; do
  kill -0 "$SERVER_PID" 2>/dev/null || break
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$BASE/" || true)"
  if [ "$code" = "200" ]; then READY=1; break; fi
  sleep 2
done
if [ "$READY" -eq 1 ]; then
  pass "Server is up after $(( $(date +%s) - t0 ))s"
else
  if kill -0 "$SERVER_PID" 2>/dev/null; then
    fail "Server did not answer within 240s; last lines of server.log:"
  else
    fail "Server process exited during startup; last lines of server.log:"
  fi
  show_tail "$RUN_DIR/server.log" 30
  finish
fi

# ============================================================================
step "HTTP API checks"

call home "$BASE/"
if [ "$HTTP_CODE" = "200" ] && grep -qi "openrefine" "$BODY"; then
  pass "Home page loads (GET /)"
else
  fail "Home page: HTTP $HTTP_CODE"
fi

call version "$BASE/command/core/get-version"
VERSION="$(json_str full_version "$BODY")"
[ -n "$VERSION" ] || VERSION="$(json_str version "$BODY")"
if [ "$HTTP_CODE" = "200" ] && [ -n "$VERSION" ]; then
  pass "Version endpoint reports $VERSION"
else
  fail "get-version: HTTP $HTTP_CODE"
fi

call csrf "$BASE/command/core/get-csrf-token"
TOKEN="$(json_str token "$BODY")"
if [ -n "$TOKEN" ]; then
  pass "CSRF token issued"
else
  fail "get-csrf-token: HTTP $HTTP_CODE, no token (the remaining checks need it)"
  finish
fi

CSV="$RUN_DIR/sample.csv"
printf 'name,city,score\nalice,Boulder,10\nbob,Denver,20\ncarol,Golden,30\n' > "$CSV"
call create -F "project-file=@$CSV" \
  "$BASE/command/core/create-project-from-upload?csrf_token=$TOKEN&format=text%2Fline-based%2F*sv&separator=%2C&header-lines=1&project-name=smoke-test"
PROJECT="$(grep -i '^location:' "$RUN_DIR/responses/create.headers" 2>/dev/null | sed -n 's/.*project=\([0-9][0-9]*\).*/\1/p' | head -n 1)"
if [ -n "$PROJECT" ]; then
  pass "Project created from CSV upload (id $PROJECT)"
else
  fail "create-project-from-upload: HTTP $HTTP_CODE, no project id (see responses/create.body)"
  finish
fi

call metadata "$BASE/command/core/get-project-metadata?project=$PROJECT"
if [ "$HTTP_CODE" = "200" ] && grep -q '"smoke-test"' "$BODY"; then
  pass "Project metadata readable (name 'smoke-test')"
else
  fail "get-project-metadata: HTTP $HTTP_CODE"
fi

call rows "$BASE/command/core/get-rows?project=$PROJECT&start=0&limit=10"
TOTAL="$(json_num total "$BODY")"
if [ "$HTTP_CODE" = "200" ] && [ "$TOTAL" = "3" ] && grep -q '"alice"' "$BODY"; then
  pass "Rows read back (3 rows)"
else
  fail "get-rows: HTTP $HTTP_CODE, total=${TOTAL:-?} (expected 3)"
fi

OPS='[{"op":"core/text-transform","engineConfig":{"facets":[],"mode":"row-based"},"columnName":"name","expression":"grel:value.toUppercase()","onError":"keep-original","repeat":false,"repeatCount":10,"description":"smoke test: uppercase name"}]'
call transform --data-urlencode "project=$PROJECT" --data-urlencode "operations=$OPS" \
  "$BASE/command/core/apply-operations?csrf_token=$TOKEN"
TRANSFORMED=0
if [ "$HTTP_CODE" = "200" ]; then
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    call rows_after "$BASE/command/core/get-rows?project=$PROJECT&start=0&limit=10"
    if grep -q '"ALICE"' "$BODY"; then TRANSFORMED=1; break; fi
    sleep 1
  done
fi
if [ "$TRANSFORMED" -eq 1 ]; then
  pass "GREL transform applied (value.toUppercase() on 'name')"
else
  fail "apply-operations: HTTP $HTTP_CODE, cells not uppercased (see responses/transform.body)"
fi

call export --data-urlencode "project=$PROJECT" --data-urlencode "format=csv" \
  --data-urlencode 'engine={"facets":[],"mode":"row-based"}' \
  "$BASE/command/core/export-rows/smoke-test.csv?csrf_token=$TOKEN"
if [ "$HTTP_CODE" = "200" ] && grep -q '^name,city,score' "$BODY" && grep -q '^ALICE,Boulder,10' "$BODY"; then
  pass "CSV export matches (header plus transformed rows)"
else
  fail "export-rows: HTTP $HTTP_CODE, unexpected content (see responses/export.body)"
fi

if [ "$KEEP_RUNNING" -eq 1 ]; then
  info "Keeping project $PROJECT so you can open it: $BASE/project?project=$PROJECT"
else
  call delete --data-urlencode "project=$PROJECT" "$BASE/command/core/delete-project?csrf_token=$TOKEN"
  if [ "$HTTP_CODE" = "200" ] && grep -q '"code"[[:space:]]*:[[:space:]]*"ok"' "$BODY"; then
    pass "Project deleted"
  else
    fail "delete-project: HTTP $HTTP_CODE"
  fi
fi

# ============================================================================
step "Server log"
EXC="$(grep -c 'Exception' "$RUN_DIR/server.log" 2>/dev/null || true)"
case "$EXC" in ''|*[!0-9]*) EXC=0 ;; esac
if [ "$EXC" -eq 0 ]; then
  pass "No exceptions in server.log"
else
  warn "$EXC line(s) mention an exception in server.log; first few:"
  grep -m 5 'Exception' "$RUN_DIR/server.log" | sed 's/^/        | /' | tee -a "$SUMMARY"
fi

finish
