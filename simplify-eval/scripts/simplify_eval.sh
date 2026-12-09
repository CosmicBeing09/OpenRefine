#!/usr/bin/env bash
#
# simplify_eval.sh: replay a real OpenRefine commit, let Claude Code's /simplify
# clean it up, and check whether behaviour is preserved.
#
# For COMMIT it:
#   1. creates a throwaway git worktree at COMMIT (your own checkout is untouched)
#   2. runs `claude -p "/simplify COMMIT^..COMMIT"` there, allowing file edits and
#      read-only git commands only, and records the full trace
#   3. snapshots the diff /simplify made (before any build can touch the files)
#   4. on the original commit, then on the /simplify version, runs:
#        - lint as CI does it (formatter:validate impsort:check)
#        - unit tests for every package the commit or /simplify touched
#        - the smoke test (build, start server, API checks)
#   5. writes report.md comparing before and after
#
# Usage (from the OpenRefine folder):
#   bash target/smoke/simplify_eval.sh [COMMIT] [--model NAME] [--budget USD] [--remove-worktree]
#
#   COMMIT             defaults to dd784b2692 (Don't escape backslashes for TSV export, #7711)
#   --model NAME       model for Claude Code (default: your Claude Code default)
#   --budget USD       stop the /simplify run once its estimated spend reaches USD
#   --remove-worktree  delete the worktree at the end (default: keep it to inspect)
#
# Results: target/simplify-eval/<commit>-<timestamp>/ (report.md, simplify.diff,
# simplify.jsonl = full Claude trace, test/lint/smoke logs)

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${OPENREFINE_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
COMMIT="dd784b2692"
MODEL=""
BUDGET=""
REMOVE_WT=0

while [ $# -gt 0 ]; do
  case "$1" in
    --model) shift; MODEL="${1:-}" ;;
    --budget) shift; BUDGET="${1:-}" ;;
    --remove-worktree) REMOVE_WT=1 ;;
    -h|--help) sed -n '2,27p' "$0"; exit 0 ;;
    -*) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    *) COMMIT="$1" ;;
  esac
  shift
done

if [ -t 1 ]; then
  G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; B=$'\033[1m'; N=$'\033[0m'
else
  G=""; R=""; Y=""; B=""; N=""
fi
LOG=/dev/null
step() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; printf '\n== %s ==\n' "$*" >> "$LOG"; }
say()  { printf '  %s\n' "$*"; printf '  %s\n' "$*" >> "$LOG"; }
ok()   { printf '  %sOK%s    %s\n' "$G" "$N" "$*"; printf '  OK    %s\n' "$*" >> "$LOG"; }
bad()  { printf '  %sFAIL%s  %s\n' "$R" "$N" "$*"; printf '  FAIL  %s\n' "$*" >> "$LOG"; }
note() { printf '  %sNOTE%s  %s\n' "$Y" "$N" "$*"; printf '  NOTE  %s\n' "$*" >> "$LOG"; }
die()  { printf '%sERROR%s %s\n' "$R" "$N" "$*" >&2; printf 'ERROR %s\n' "$*" >> "$LOG"; exit 1; }

# ============================================================================
step "Preflight"
cd "$REPO" 2>/dev/null && [ -x ./refine ] || die "No OpenRefine checkout at $REPO (set OPENREFINE_DIR)"
[ -f "$SCRIPT_DIR/smoke_test.sh" ] || die "smoke_test.sh must sit next to this script"
for t in git claude node curl; do
  command -v "$t" >/dev/null 2>&1 || die "'$t' not found on PATH"
done

if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then
  jh="$(/usr/libexec/java_home -v 21+ 2>/dev/null || true)"
  if [ -n "$jh" ]; then export JAVA_HOME="$jh"; fi
fi
MVN=""
if [ -n "${MAVEN_HOME:-}" ] && [ -x "$MAVEN_HOME/bin/mvn" ]; then MVN="$MAVEN_HOME/bin/mvn"
elif command -v mvn >/dev/null 2>&1; then MVN="$(command -v mvn)"
else MVN="$(ls -d "$HOME"/.m2/wrapper/dists/apache-maven-3.9*/*/apache-maven-3.9*/bin/mvn 2>/dev/null | sort | tail -n 1)"
fi
[ -n "$MVN" ] && [ -x "$MVN" ] || die "Maven not found (brew install maven)"

SHA="$(git rev-parse --verify --quiet "$COMMIT^{commit}")" || die "Unknown commit: $COMMIT"
[ "$(git rev-list --parents -n 1 "$SHA" | wc -w | tr -d ' ')" = "2" ] || die "$COMMIT is a merge or root commit; pick an ordinary commit"
PARENT="$(git rev-parse "$SHA^")"
SHORT="$(git rev-parse --short=10 "$SHA")"
SUBJECT="$(git log -1 --format=%s "$SHA")"
CLAUDE_VERSION="$(claude --version 2>/dev/null | head -n 1)"

TS="$(date +%Y%m%d-%H%M%S)"
EVAL_DIR="$REPO/target/simplify-eval"
RES="$EVAL_DIR/$SHORT-$TS"
WT="$EVAL_DIR/worktrees/$SHORT-$TS"
mkdir -p "$RES" "$EVAL_DIR/worktrees"
LOG="$RES/run.log"
: > "$LOG"

say "Commit:      $SHORT $SUBJECT"
say "Claude Code: ${CLAUDE_VERSION:-unknown}${MODEL:+ (model: $MODEL)}"
say "Java:        ${JAVA_HOME:-$(command -v java)}"
say "Maven:       $MVN"
say "Results:     $RES"

git show --stat --format='commit %H%nAuthor: %an%nDate:   %ad%n%n    %s%n' "$SHA" > "$RES/commit.txt"
git diff "$PARENT" "$SHA" > "$RES/commit.diff"

# ============================================================================
step "Create worktree at $SHORT"
git worktree add --detach "$WT" "$SHA" >> "$LOG" 2>&1 || die "git worktree add failed (see $LOG)"
ok "Worktree: $WT"

# Instruction files Claude Code will load from this directory and its parents
CLAUDE_MDS=""
d="$WT"
while [ "$d" != "/" ]; do
  for f in CLAUDE.md CLAUDE.local.md .claude/CLAUDE.md; do
    if [ -f "$d/$f" ]; then CLAUDE_MDS="$CLAUDE_MDS $d/$f"; fi
  done
  d="$(dirname "$d")"
done
if [ -f "$HOME/.claude/CLAUDE.md" ]; then CLAUDE_MDS="$CLAUDE_MDS $HOME/.claude/CLAUDE.md"; fi
if [ -n "$CLAUDE_MDS" ]; then
  note "Claude will also read these instruction files:$CLAUDE_MDS"
fi

# ============================================================================
step "Run /simplify $SHORT^..$SHORT (usually 5-15 minutes)"
EXTRA=()
if [ -n "$MODEL" ]; then EXTRA+=(--model "$MODEL"); fi
if [ -n "$BUDGET" ]; then EXTRA+=(--max-budget-usd "$BUDGET"); fi

t0=$(date +%s)
( cd "$WT" && exec claude -p "/simplify $PARENT..$SHA" \
    --output-format stream-json --verbose \
    --permission-mode acceptEdits \
    ${EXTRA[@]+"${EXTRA[@]}"} \
    --allowedTools "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" \
                   "Bash(git status *)" "Bash(git rev-parse *)" "Bash(git branch *)" \
                   "Bash(git merge-base *)" \
) > "$RES/simplify.jsonl" 2> "$RES/simplify.stderr" < /dev/null &
CLAUDE_PID=$!
trap 'kill "$CLAUDE_PID" 2>/dev/null; exit 130' INT TERM
while kill -0 "$CLAUDE_PID" 2>/dev/null; do
  sleep 15
  n="$(grep -o '"type":"tool_use"' "$RES/simplify.jsonl" 2>/dev/null | wc -l | tr -d ' ')"
  e=$(( $(date +%s) - t0 ))
  printf '\r  ... %dm%02ds elapsed, %s tool calls so far ' $((e / 60)) $((e % 60)) "$n"
done
wait "$CLAUDE_PID"; CLAUDE_RC=$?
trap - INT TERM
printf '\r%60s\r' ""
CLAUDE_SECS=$(( $(date +%s) - t0 ))
if [ "$CLAUDE_RC" -eq 0 ]; then
  ok "Claude finished in $((CLAUDE_SECS / 60))m$((CLAUDE_SECS % 60))s"
else
  bad "Claude exited with code $CLAUDE_RC after ${CLAUDE_SECS}s (see simplify.stderr)"
fi

cat > "$RES/parse_trace.mjs" <<'NODE'
import fs from 'node:fs';
const lines = fs.readFileSync(process.argv[2], 'utf8').split('\n');
let init = null, result = null;
const mainTools = {}, subTools = {}, agents = [];
for (const line of lines) {
  if (!line.trim()) continue;
  let m; try { m = JSON.parse(line); } catch { continue; }
  if (m.type === 'system' && m.subtype === 'init') init = m;
  if (m.type === 'result') result = m;
  if (m.type === 'assistant' && Array.isArray(m.message?.content)) {
    for (const c of m.message.content) {
      if (c.type !== 'tool_use') continue;
      const bucket = m.parent_tool_use_id ? subTools : mainTools;
      bucket[c.name] = (bucket[c.name] || 0) + 1;
      if (!m.parent_tool_use_id && (c.name === 'Agent' || c.name === 'Task')) {
        agents.push(c.input?.description || c.input?.subagent_type || '(no description)');
      }
    }
  }
}
const fmt = o => Object.entries(o).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} x${v}`).join(', ') || 'none';
const out = [];
out.push(`- Claude Code: ${init?.claude_code_version ?? '?'}, model: ${init?.model ?? '?'}, session: ${init?.session_id ?? '?'}`);
if (result) {
  const cost = typeof result.total_cost_usd === 'number' ? `$${result.total_cost_usd.toFixed(2)} (estimate)` : '?';
  out.push(`- Outcome: ${result.subtype}${result.is_error ? ' (error)' : ''}, ${result.num_turns} turns, ${(result.duration_ms / 60000).toFixed(1)} min, cost ${cost}`);
} else {
  out.push('- Outcome: no result message (run interrupted or failed)');
}
out.push(`- Subagents launched: ${agents.length}${agents.length ? ' (' + agents.join('; ') + ')' : ''}`);
out.push(`- Tool calls, main agent: ${fmt(mainTools)}`);
out.push(`- Tool calls, inside subagents: ${fmt(subTools)}`);
const denials = result?.permission_denials ?? [];
out.push(`- Permission denials: ${denials.length}${denials.length ? ' (' + denials.map(d => d.tool_name + (d.tool_input?.command ? ': ' + d.tool_input.command : '')).join('; ') + ')' : ''}`);
out.push('', '### Claude\'s final summary', '', result?.result ?? '(none)');
console.log(out.join('\n'));
NODE
node "$RES/parse_trace.mjs" "$RES/simplify.jsonl" > "$RES/claude-summary.md" 2>> "$LOG"

# ============================================================================
step "Snapshot what /simplify changed"
git -C "$WT" add -A >> "$LOG" 2>&1
if git -C "$WT" diff --cached --quiet; then
  NO_CHANGES=1
  : > "$RES/simplify.diff"; : > "$RES/simplify.stat"
  note "/simplify made no changes"
  SIMP="$SHA"
else
  NO_CHANGES=0
  git -C "$WT" -c user.name=simplify-eval -c user.email=simplify-eval@localhost -c commit.gpgsign=false \
    commit -q --no-verify -m "/simplify output for $SHORT" >> "$LOG" 2>&1
  SIMP="$(git -C "$WT" rev-parse HEAD)"
  git -C "$WT" diff "$SHA" "$SIMP" > "$RES/simplify.diff"
  git -C "$WT" diff --stat "$SHA" "$SIMP" > "$RES/simplify.stat"
  ok "$(tail -n 1 "$RES/simplify.stat" | sed 's/^ *//')"
  sed 's/^/        /' "$RES/simplify.stat"
fi
SIMP_FILES="$(git -C "$WT" diff --name-only "$SHA" "$SIMP")"
TESTS_EDITED="$(printf '%s\n' "$SIMP_FILES" | grep -E '(^|/)tests?/|Tests?\.java$' || true)"

# Modules and test patterns: every package touched by the commit or by /simplify
MODULES=""; PATTERNS=""
ALL_FILES="$( (git diff --name-only "$PARENT" "$SHA"; printf '%s\n' "$SIMP_FILES") | sort -u)"
while IFS= read -r f; do
  case "$f" in *.java) ;; *) continue ;; esac
  case "$f" in
    modules/*/*|extensions/*/*) mod="$(printf '%s' "$f" | cut -d/ -f1-2)" ;;
    main/*|server/*) mod="${f%%/*}" ;;
    *) continue ;;
  esac
  pkg="$(printf '%s' "$f" | sed -E 's#^.*/(src/main/java|src/test/java|tests/server/src|src)/##; s#/[^/]+\.java$##')"
  MODULES="$MODULES,$mod"
  PATTERNS="$PATTERNS,$pkg/*Test*.java"
done <<EOF
$ALL_FILES
EOF
MODULES="$(printf '%s\n' "$MODULES" | tr ',' '\n' | awk 'NF && !seen[$0]++' | paste -s -d, -)"
PATTERNS="$(printf '%s\n' "$PATTERNS" | tr ',' '\n' | awk 'NF && !seen[$0]++' | paste -s -d, -)"
say "Maven modules: ${MODULES:-none}"
say "Test filter:   ${PATTERNS:-none}"

# ============================================================================
# One evaluation phase: lint, unit tests, smoke test. Results go in PH_* vars.
run_phase() {
  local phase="$1" rev="$2"
  git -C "$WT" checkout -q -f --detach "$rev" >> "$LOG" 2>&1 || die "checkout $rev failed"

  # Lint first: the build re-sorts imports in place, so check the untouched sources
  if [ -n "$MODULES" ]; then
    if (cd "$WT" && "$MVN" -B -pl "$MODULES" formatter:validate impsort:check) > "$RES/lint-$phase.log" 2>&1; then
      PH_LINT="pass"; ok "Lint (formatter + import order) passes"
    else
      PH_LINT="FAIL"; bad "Lint fails (see lint-$phase.log)"
      grep -E '^\[ERROR\]' "$RES/lint-$phase.log" | head -n 5 | sed 's/^/        | /'
    fi
  else
    PH_LINT="skipped"
  fi

  # Unit tests for the touched packages
  if [ -n "$MODULES" ]; then
    (cd "$WT" && "$MVN" -B -pl "$MODULES" -am clean test \
        -Dtest="$PATTERNS" -Dsurefire.failIfNoSpecifiedTests=false) > "$RES/tests-$phase.log" 2>&1
    local rc=$?
    local totals
    totals="$(grep -E '^\[(INFO|WARNING|ERROR)\] Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+$' "$RES/tests-$phase.log" \
      | sed -E 's/.*Tests run: ([0-9]+), Failures: ([0-9]+), Errors: ([0-9]+), Skipped: ([0-9]+)$/\1 \2 \3 \4/' \
      | awk '{r+=$1; f+=$2; e+=$3; s+=$4} END {printf "%d %d %d %d", r, f, e, s}')"
    # shellcheck disable=SC2086 # split "run failed errors skipped" into $1..$4
    set -- $totals
    PH_TESTS="$1 run, $2 failed, $3 errors, $4 skipped"
    if [ "$rc" -eq 0 ] && [ "$1" -gt 0 ]; then
      PH_TESTS_OK=1; ok "Unit tests: $PH_TESTS"
    elif [ "$rc" -eq 0 ]; then
      PH_TESTS_OK=1; PH_TESTS="no tests matched the filter"; note "Unit tests: $PH_TESTS"
    else
      PH_TESTS_OK=0
      if [ "$1" -eq 0 ]; then PH_TESTS="build failed before tests ran"; fi
      bad "Unit tests: $PH_TESTS (see tests-$phase.log)"
      grep -E '^\[ERROR\] (  [A-Za-z]|.*\.java:\[)' "$RES/tests-$phase.log" | head -n 8 | sed 's/^/        | /'
    fi
  else
    PH_TESTS="skipped (no Java files)"; PH_TESTS_OK=1
  fi

  # Smoke test (builds with ./refine build, starts the server, exercises the API)
  if OPENREFINE_DIR="$WT" bash "$SCRIPT_DIR/smoke_test.sh" > "$RES/smoke-$phase.out" 2>&1; then
    PH_SMOKE_OK=1
  else
    PH_SMOKE_OK=0
  fi
  cp "$SCRIPT_DIR/latest-summary.txt" "$RES/smoke-$phase.txt" 2>/dev/null
  PH_SMOKE="$(grep -o '[0-9]* passed, [0-9]* failed' "$RES/smoke-$phase.txt" 2>/dev/null | head -n 1)"
  [ -n "$PH_SMOKE" ] || PH_SMOKE="did not complete"
  if [ "$PH_SMOKE_OK" -eq 1 ]; then ok "Smoke test: $PH_SMOKE"; else bad "Smoke test: $PH_SMOKE (see smoke-$phase.txt)"; fi
}

step "Before: original commit $SHORT"
run_phase before "$SHA"
B_LINT="$PH_LINT"; B_TESTS="$PH_TESTS"; B_TESTS_OK="$PH_TESTS_OK"; B_SMOKE="$PH_SMOKE"; B_SMOKE_OK="$PH_SMOKE_OK"

if [ "$NO_CHANGES" -eq 0 ]; then
  step "After: /simplify version"
  run_phase after "$SIMP"
  A_LINT="$PH_LINT"; A_TESTS="$PH_TESTS"; A_TESTS_OK="$PH_TESTS_OK"; A_SMOKE="$PH_SMOKE"; A_SMOKE_OK="$PH_SMOKE_OK"
  # Did the build have to re-sort imports or reformat /simplify's files?
  DRIFT="$(git -C "$WT" diff --name-only | tr '\n' ' ')"
else
  A_LINT="-"; A_TESTS="-"; A_TESTS_OK=1; A_SMOKE="-"; A_SMOKE_OK=1; DRIFT=""
fi
git -C "$WT" checkout -q -f --detach "$SIMP" >> "$LOG" 2>&1

# ============================================================================
step "Report"
if [ "$NO_CHANGES" -eq 1 ]; then
  VERDICT="/simplify made no changes to this commit."
elif [ "$B_TESTS_OK" -eq 1 ] && [ "$B_SMOKE_OK" -eq 1 ] && { [ "$A_TESTS_OK" -eq 0 ] || [ "$A_SMOKE_OK" -eq 0 ]; }; then
  VERDICT="REGRESSION: the original commit passes but the /simplify version fails (see the table)."
elif [ "$B_TESTS_OK" -eq 0 ] || [ "$B_SMOKE_OK" -eq 0 ]; then
  VERDICT="The original commit already fails some checks here, so compare before and after with care."
else
  VERDICT="Behaviour preserved as far as these checks can tell: tests and smoke test pass before and after."
fi
if [ "$A_LINT" = "FAIL" ] && [ "$B_LINT" = "pass" ]; then
  VERDICT="$VERDICT /simplify's changes would fail OpenRefine's CI lint step."
fi

{
  printf '# /simplify evaluation: %s\n\n' "$SHORT"
  printf '**Commit:** %s %s  \n' "$SHORT" "$SUBJECT"
  printf '**Date:** %s  \n' "$(date '+%Y-%m-%d %H:%M')"
  printf '**Claude Code:** %s%s  \n' "${CLAUDE_VERSION:-?}" "${MODEL:+, model $MODEL}"
  printf '**Worktree:** %s\n\n' "$WT"
  printf '## Verdict\n\n%s\n\n' "$VERDICT"
  printf '## Checks\n\n'
  printf '| Check | Before (original commit) | After (/simplify) |\n|---|---|---|\n'
  printf '| Lint (formatter + import order, as in CI) | %s | %s |\n' "$B_LINT" "$A_LINT"
  printf '| Unit tests in touched packages | %s | %s |\n' "$B_TESTS" "$A_TESTS"
  printf '| Smoke test | %s | %s |\n\n' "$B_SMOKE" "$A_SMOKE"
  printf 'Test filter: `%s` in modules `%s`\n\n' "${PATTERNS:-none}" "${MODULES:-none}"
  printf '## What /simplify changed\n\n'
  if [ "$NO_CHANGES" -eq 1 ]; then
    printf 'No changes.\n\n'
  else
    printf '```\n%s\n```\n\n' "$(cat "$RES/simplify.stat")"
    if [ -n "$TESTS_EDITED" ]; then printf '**Note:** /simplify edited test files: %s\n\n' "$(printf '%s' "$TESTS_EDITED" | tr '\n' ' ')"; fi
    if [ -n "$DRIFT" ]; then printf '**Note:** the build re-sorted imports or reformatted: %s\n\n' "$DRIFT"; fi
    printf 'Full diff: `simplify.diff`\n\n'
  fi
  printf '## The Claude run\n\n'
  cat "$RES/claude-summary.md"
  printf '\n\n## Files in this folder\n\n'
  printf -- '- `commit.diff`: the original commit\n- `simplify.diff`: what /simplify changed\n'
  printf -- '- `simplify.jsonl`: full Claude Code trace (stream-json)\n- `lint-*.log`, `tests-*.log`, `smoke-*.txt`: check logs\n'
} > "$RES/report.md"

printf '\n%s%s%s\n' "$B" "$VERDICT" "$N"
printf '\n  | Check      | Before            | After\n'
printf '  | Lint       | %-17s | %s\n' "$B_LINT" "$A_LINT"
printf '  | Unit tests | %-17s | %s\n' "$B_TESTS" "$A_TESTS"
printf '  | Smoke test | %-17s | %s\n' "$B_SMOKE" "$A_SMOKE"
printf '\n  Report: %s/report.md\n' "$RES"

if [ "$REMOVE_WT" -eq 1 ]; then
  git worktree remove --force "$WT" >> "$LOG" 2>&1 && say "Worktree removed"
else
  say "Worktree kept for inspection. Remove it with:"
  say "  git worktree remove --force \"$WT\""
fi
