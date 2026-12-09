#!/usr/bin/env bash
#
# simplify_batch.sh: run Claude Code's /simplify on commits one at a time and evaluate
# every result with RefactoringMiner, structural metrics and before/after checks.
#
# Usage (from the repository, or pass --repo):
#   bash simplify_batch.sh TARGET [TARGET...] [options]
#
# TARGET can be:
#   <commit>       one commit (sha, tag, HEAD~3, ...)
#   <A>..<B>       every non-merge commit in the range, oldest first
#   <branch>       the commits on <branch> that are not on --base, oldest first
#
# Each commit C is evaluated on its own, in a fresh git worktree at C:
#   1. claude -p "/simplify C^..C" edits the code (file edits + read-only git only)
#   2. its changes are saved as a commit, with the full Claude trace and reviewer reports
#   3. RefactoringMiner runs on C (what the developer did) and on the /simplify commit
#   4. structural metrics: lines, methods added/removed, superclass changes, tests edited
#   5. lint and unit tests run on C and on the /simplify version (optional smoke test)
#   6. a per-commit report.md is written and the summary is refreshed
#
# Options:
#   --repo PATH          repository to evaluate (default: the repo this script sits in)
#   --base REF           base for branch targets (default: master, main, origin/master, origin/main)
#   --last N             keep only the N most recent selected commits
#   --model NAME         Claude model: a full name like claude-opus-5-5 (recommended, pinned) or an
#                        alias like opus, which follows the newest Opus (default: Claude Code's default)
#   --effort LEVEL       effort level: low, medium, high, xhigh, max or ultracode (default: your settings)
#   --budget USD         stop a /simplify run once its estimated spend reaches USD
#   --timeout T          limit per /simplify run: minutes, or seconds with an s suffix (default: 30)
#   --no-checks          skip the before/after lint and unit tests
#   --smoke              also run smoke_test.sh before/after (OpenRefine only)
#   --test-cmd CMD       custom test command, run in the worktree (exit code decides pass/fail)
#   --lint-cmd CMD       custom lint command, run in the worktree
#   --no-rm              skip RefactoringMiner
#   --include-non-java   also evaluate commits that change no .java files
#   --allow-mcp          let Claude load your MCP servers (default: none, via --strict-mcp-config)
#   --no-user-settings   ignore your user-level Claude settings (--setting-sources project,local)
#   --keep-worktrees     keep each commit's worktree for inspection
#   --save-branches      keep each /simplify result as a branch simplify/<commit> (parent = the original
#                        commit), so `git diff <commit> simplify/<commit>` shows what /simplify did
#   --branch-prefix P    prefix for --save-branches (default: simplify/)
#   --out DIR            results folder; rerunning with the same DIR resumes and skips finished commits
#   --dry-run            list the commits and what would happen to each, then stop
#
# Environment: RM=/path/to/RefactoringMiner, JAVA_HOME, MAVEN_HOME
#
# Results (default: <this script's folder>/batch/<repo>-<timestamp>/):
#   summary.md, summary.csv     one row per commit
#   <commit>/report.md          everything about one commit
#   <commit>/claude/            stream-json trace, Claude's summary, reviewer reports and transcripts
#   <commit>/rm/                RefactoringMiner JSON for the upstream commit and the /simplify commit
#   <commit>/checks/            lint, test and smoke logs
#
# The /simplify result is always committed inside the temporary worktree (RefactoringMiner needs a
# commit), but that commit is on no branch and git eventually discards it once the worktree is removed.
# Use --save-branches to keep it. List or delete saved branches with:
#   git branch --list 'simplify/*'
#   git branch -D $(git branch --list 'simplify/*' --format='%(refname:short)')

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${OPENREFINE_DIR:-}"
BASE=""; LAST=""; MODEL=""; EFFORT=""; BUDGET=""; TIMEOUT="30"; OUT=""
CHECKS=1; SMOKE=0; TEST_CMD=""; LINT_CMD=""; USE_RM=1; INCLUDE_NON_JAVA=0
ALLOW_MCP=0; NO_USER_SETTINGS=0; KEEP_WT=0; DRY_RUN=0; SAVE_BRANCHES=0; BRANCH_PREFIX="simplify/"
TARGETS=()

need_arg() { [ $# -ge 2 ] && [ -n "$2" ] || { echo "$1 needs a value" >&2; exit 2; }; }
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) need_arg "$@"; REPO="$2"; shift ;;
    --base) need_arg "$@"; BASE="$2"; shift ;;
    --last) need_arg "$@"; LAST="$2"; shift ;;
    --model) need_arg "$@"; MODEL="$2"; shift ;;
    --effort) need_arg "$@"; EFFORT="$2"; shift ;;
    --budget) need_arg "$@"; BUDGET="$2"; shift ;;
    --timeout) need_arg "$@"; TIMEOUT="$2"; shift ;;
    --out) need_arg "$@"; OUT="$2"; shift ;;
    --test-cmd) need_arg "$@"; TEST_CMD="$2"; shift ;;
    --lint-cmd) need_arg "$@"; LINT_CMD="$2"; shift ;;
    --no-checks) CHECKS=0 ;;
    --smoke) SMOKE=1 ;;
    --no-rm) USE_RM=0 ;;
    --include-non-java) INCLUDE_NON_JAVA=1 ;;
    --allow-mcp) ALLOW_MCP=1 ;;
    --no-user-settings) NO_USER_SETTINGS=1 ;;
    --keep-worktrees) KEEP_WT=1 ;;
    --save-branches) SAVE_BRANCHES=1 ;;
    --branch-prefix) need_arg "$@"; BRANCH_PREFIX="$2"; shift ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) sed -n '2,59p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    *) TARGETS+=("$1") ;;
  esac
  shift
done

case "$TIMEOUT" in
  *[!0-9s]*|s|*s*s) echo "--timeout must be minutes (30) or seconds (90s)" >&2; exit 2 ;;
  *s) TIMEOUT_SECS="${TIMEOUT%s}" ;;
  *) TIMEOUT_SECS=$(( ${TIMEOUT:-30} * 60 )) ;;
esac
case "$TIMEOUT_SECS" in ''|*[!0-9]*) echo "--timeout must be minutes (30) or seconds (90s)" >&2; exit 2 ;; esac
case "$EFFORT" in
  ""|low|medium|high|xhigh|max|ultracode) ;;
  *) echo "--effort must be low, medium, high, xhigh, max or ultracode" >&2; exit 2 ;;
esac
case "$LAST" in ''|*[!0-9]*) [ -z "$LAST" ] || { echo "--last needs a number" >&2; exit 2; } ;; esac

if [ -t 1 ]; then G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; B=$'\033[1m'; N=$'\033[0m'; else G=""; R=""; Y=""; B=""; N=""; fi
LOG=/dev/null
log()  { printf '%s\n' "$*" >> "$LOG"; }
step() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; log ""; log "== $* =="; }
say()  { printf '  %s\n' "$*"; log "  $*"; }
ok()   { printf '  %sOK%s    %s\n' "$G" "$N" "$*"; log "  OK    $*"; }
bad()  { printf '  %sFAIL%s  %s\n' "$R" "$N" "$*"; log "  FAIL  $*"; }
note() { printf '  %sNOTE%s  %s\n' "$Y" "$N" "$*"; log "  NOTE  $*"; }
die()  { printf '%sERROR%s %s\n' "$R" "$N" "$*" >&2; log "ERROR $*"; exit 1; }

# ============================================================================
# Preflight
# ============================================================================
[ ${#TARGETS[@]} -gt 0 ] || { sed -n '2,59p' "$0" | sed 's/^# \{0,1\}//'; echo; die "Give at least one TARGET (commit, range or branch)"; }
[ -n "$REPO" ] || REPO="$(cd "$SCRIPT_DIR" && git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$REPO" ] || die "Not inside a git repository; pass --repo PATH"
REPO="$(cd "$REPO" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)" || die "--repo is not a git repository"
cd "$REPO" || die "cannot cd to $REPO"
REPO_NAME="$(basename "$REPO")"

for t in git node; do command -v "$t" >/dev/null 2>&1 || die "'$t' not found on PATH"; done
if [ "$DRY_RUN" -eq 0 ]; then command -v claude >/dev/null 2>&1 || die "'claude' not found on PATH"; fi

# ---- commit selection -------------------------------------------------------
resolve_base() {
  if [ -n "$BASE" ]; then git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "Unknown --base: $BASE"; echo "$BASE"; return; fi
  for b in master main origin/master origin/main; do
    if git rev-parse --verify --quiet "$b^{commit}" >/dev/null; then echo "$b"; return; fi
  done
  die "No master/main branch found; pass --base REF"
}

SELECTED=""
USED_BASE=""
for t in "${TARGETS[@]}"; do
  case "$t" in
    *..*)
      list="$(git rev-list --reverse --no-merges "$t" 2>/dev/null)" || die "Bad range: $t"
      [ -n "$list" ] || echo "  note: range $t has no non-merge commits" ;;
    *)
      if git show-ref --verify --quiet "refs/heads/$t" || git show-ref --verify --quiet "refs/remotes/$t"; then
        USED_BASE="$(resolve_base)" || exit 1
        list="$(git rev-list --reverse --no-merges "$USED_BASE..$t")"
        [ -n "$list" ] || echo "  note: branch $t has no commits beyond $USED_BASE (use a range like $t~10..$t, or --base)"
      else
        list="$(git rev-parse --verify --quiet "$t^{commit}")" || die "Unknown commit, range or branch: $t"
      fi ;;
  esac
  SELECTED="$SELECTED$list"$'\n'
done
SELECTED="$(printf '%s' "$SELECTED" | awk 'NF && !seen[$0]++')"
if [ -n "$LAST" ]; then SELECTED="$(printf '%s\n' "$SELECTED" | tail -n "$LAST")"; fi
[ -n "$SELECTED" ] || die "No commits selected"
TOTAL="$(printf '%s\n' "$SELECTED" | wc -l | tr -d ' ')"

# skip_reason SHA -> prints skipped-root / skipped-merge / skipped-non-java, or nothing
skip_reason() {
  local np
  np="$(git rev-list --parents -n 1 "$1" | wc -w | tr -d ' ')"
  if [ "$np" -eq 1 ]; then echo skipped-root; return; fi
  if [ "$np" -gt 2 ]; then echo skipped-merge; return; fi
  if [ "$INCLUDE_NON_JAVA" -eq 0 ] && ! git diff --name-only "$1^" "$1" | grep -q '\.java$'; then echo skipped-non-java; fi
}

if [ "$DRY_RUN" -eq 1 ]; then
  step "Dry run: $TOTAL commit(s) in $REPO_NAME${USED_BASE:+ (base $USED_BASE)}"
  n=0
  while IFS= read -r sha; do
    n=$((n + 1)); r="$(skip_reason "$sha")"
    printf '  %3d  %s  %-18s %s\n' "$n" "$(git rev-parse --short=10 "$sha")" "${r:-evaluate}" "$(git log -1 --format=%s "$sha" | cut -c1-70)"
  done <<EOF
$SELECTED
EOF
  exit 0
fi

# ---- tools ------------------------------------------------------------------
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then
  jh="$(/usr/libexec/java_home -v 21+ 2>/dev/null || /usr/libexec/java_home -v 17+ 2>/dev/null || true)"
  if [ -n "$jh" ]; then export JAVA_HOME="$jh"; fi
fi
MVN=""
if [ -n "${MAVEN_HOME:-}" ] && [ -x "$MAVEN_HOME/bin/mvn" ]; then MVN="$MAVEN_HOME/bin/mvn"
elif command -v mvn >/dev/null 2>&1; then MVN="$(command -v mvn)"
else MVN="$(ls -d "$HOME"/.m2/wrapper/dists/apache-maven-3.9*/*/apache-maven-3.9*/bin/mvn 2>/dev/null | sort | tail -n 1)"
fi
RMBIN=""
if [ "$USE_RM" -eq 1 ]; then
  RMBIN="${RM:-}"
  if [ -z "$RMBIN" ]; then
    for c in RefactoringMiner refactoringminer RefactoringMiner.sh; do
      if command -v "$c" >/dev/null 2>&1; then RMBIN="$(command -v "$c")"; break; fi
    done
  fi
fi
CLAUDE_VERSION="$(claude --version 2>/dev/null | head -n 1)"

# ---- results folder -----------------------------------------------------------
TS="$(date +%Y%m%d-%H%M%S)"
[ -n "$OUT" ] || OUT="$SCRIPT_DIR/batch/$REPO_NAME-$TS"
mkdir -p "$OUT/lib" "$OUT/worktrees" || die "Cannot create $OUT"
OUT="$(cd "$OUT" && pwd)"
LOG="$OUT/batch.log"
log "=== batch started $(date '+%Y-%m-%d %H:%M:%S') ==="
: > "$OUT/commits.txt"
while IFS= read -r sha; do printf '%s %s\n' "$sha" "$(git rev-parse --short=10 "$sha")" >> "$OUT/commits.txt"; done <<EOF
$SELECTED
EOF
{
  echo "REPO=$REPO"
  echo "TARGETS=${TARGETS[*]}"
  echo "BASE=$USED_BASE"
  echo "LAST=$LAST"
  echo "MODEL=${MODEL:-Claude Code default}"
  echo "EFFORT=${EFFORT:-from your settings}"
  echo "BUDGET=$BUDGET"
  echo "TIMEOUT_SECS=$TIMEOUT_SECS"
  echo "CHECKS=$CHECKS"
  echo "SMOKE=$SMOKE"
  echo "TEST_CMD=$TEST_CMD"
  echo "LINT_CMD=$LINT_CMD"
  echo "MCP=$([ "$ALLOW_MCP" -eq 1 ] && echo 'user MCP servers allowed' || echo 'none (--strict-mcp-config)')"
  echo "USER_SETTINGS=$([ "$NO_USER_SETTINGS" -eq 1 ] && echo ignored || echo loaded)"
  echo "CLAUDE_VERSION=$CLAUDE_VERSION"
  echo "REFACTORINGMINER=${RMBIN:-not used}"
  echo "JAVA_HOME=${JAVA_HOME:-}"
  echo "MAVEN=${MVN:-}"
  echo "SAVE_BRANCHES=$([ "$SAVE_BRANCHES" -eq 1 ] && echo "${BRANCH_PREFIX}<commit>" || echo no)"
  echo "STARTED=$(date '+%Y-%m-%d %H:%M')"
} > "$OUT/batch.env"

step "Batch: $TOTAL commit(s) in $REPO_NAME"
say "Targets:      ${TARGETS[*]}${USED_BASE:+ (base $USED_BASE)}${LAST:+, last $LAST}"
say "Claude Code:  ${CLAUDE_VERSION:-unknown}, model: ${MODEL:-default}, effort: ${EFFORT:-from settings}, MCP: $([ "$ALLOW_MCP" -eq 1 ] && echo yours || echo none)"
case "$MODEL" in ""|claude-*) ;; *) note "--model $MODEL is an alias; pass the full name (e.g. claude-opus-5-5) to pin the exact model" ;; esac
say "Limits:       ${TIMEOUT_SECS}s per commit${BUDGET:+, \$$BUDGET per commit}"
say "RefactoringMiner: ${RMBIN:-not used}"
if [ "$USE_RM" -eq 1 ] && [ -z "$RMBIN" ]; then note "RefactoringMiner not found on PATH (set RM=...); continuing without it"; fi
say "Checks:       $([ "$CHECKS" -eq 1 ] && echo "lint + unit tests${TEST_CMD:+ (custom)}" || echo off)$([ "$SMOKE" -eq 1 ] && echo ' + smoke test')"
say "Branches:     $([ "$SAVE_BRANCHES" -eq 1 ] && echo "each /simplify result saved as ${BRANCH_PREFIX}<commit>" || echo "not saved (use --save-branches to keep the commits)")"
say "Results:      $OUT"

# ---- the Node helper (trace parsing, metrics, reports, summary) ---------------
cat > "$OUT/lib/batch_lib.mjs" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';

const [cmd, ...args] = process.argv.slice(2);
const readJSON = (p, d = null) => { try { return JSON.parse(fs.readFileSync(p, 'utf8')); } catch { return d; } };
const readText = (p, d = '') => { try { return fs.readFileSync(p, 'utf8'); } catch { return d; } };
const readEnv = p => {
  const o = {};
  for (const l of readText(p).split('\n')) { const i = l.indexOf('='); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1); }
  return o;
};
const slug = s => (String(s || 'agent').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40)) || 'agent';
const textOf = c => typeof c === 'string' ? c
  : Array.isArray(c) ? c.map(x => (x && x.type === 'text') ? x.text : '').join('\n') : '';
const tally = items => {
  const o = {}; for (const x of items) o[x] = (o[x] || 0) + 1;
  return Object.entries(o).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} x${v}`).join(', ');
};
const git = (repo, ...a) => {
  try { return execFileSync('git', ['-C', repo, ...a], { encoding: 'utf8', maxBuffer: 256 << 20, stdio: ['ignore', 'pipe', 'ignore'] }); }
  catch { return null; }
};
function lastAssistantText(file) {
  let last = '';
  for (const line of readText(file).split('\n')) {
    if (!line.trim()) continue;
    let m; try { m = JSON.parse(line); } catch { continue; }
    const msg = m.message || m;
    if ((m.type === 'assistant' || msg.role === 'assistant') && Array.isArray(msg.content)) {
      const t = msg.content.filter(c => c && c.type === 'text').map(c => c.text).join('\n').trim();
      if (t) last = t;
    }
  }
  return last;
}

// ---------------------------------------------------------------- trace <claude_dir>
function trace(cdir) {
  let init = null, result = null;
  const toolsMain = [], toolsSub = [], agents = [], byUseId = {}, notes = [];
  const modelsMain = new Set(), modelsByParent = {};
  const realModel = x => x && !String(x).startsWith('<');
  for (const line of readText(path.join(cdir, 'simplify.jsonl')).split('\n')) {
    if (!line.trim()) continue;
    let m; try { m = JSON.parse(line); } catch { continue; }
    if (m.type === 'system' && m.subtype === 'init') init = m;
    else if (m.type === 'result') result = m;
    else if (m.type === 'assistant' && Array.isArray(m.message?.content)) {
      const mdl = m.message?.model;
      if (realModel(mdl)) { if (m.parent_tool_use_id) (modelsByParent[m.parent_tool_use_id] ||= new Set()).add(mdl); else modelsMain.add(mdl); }
      for (const c of m.message.content) {
        if (c.type !== 'tool_use') continue;
        (m.parent_tool_use_id ? toolsSub : toolsMain).push(c.name);
        if (!m.parent_tool_use_id && (c.name === 'Agent' || c.name === 'Task')) {
          const a = { description: c.input?.description || c.input?.subagent_type || 'agent', toolUseId: c.id, agentId: null, outputFile: null, report: null, transcript: null, models: new Set() };
          agents.push(a); byUseId[c.id] = a;
        }
      }
    } else if (m.type === 'user' && !m.parent_tool_use_id) {
      const content = m.message?.content;
      if (typeof content === 'string') { if (content.trim()) notes.push(content.trim()); continue; }
      for (const c of content || []) {
        if (c.type === 'tool_result' && byUseId[c.tool_use_id]) {
          const a = byUseId[c.tool_use_id], t = textOf(c.content);
          const id = t.match(/agentId:\s*([A-Za-z0-9_-]+)/), of = t.match(/output_file:\s*(\S+)/);
          if (id) a.agentId = id[1];
          if (of) a.outputFile = of[1];
          if (!/Async agent launched/i.test(t) && t.trim()) a.report = t.trim();   // synchronous agents return the report here
        } else if (c.type === 'text' && c.text.trim()) notes.push(c.text.trim());
      }
    }
  }
  const session = init?.session_id || result?.session_id || null;

  // Reviewer transcripts: the output_file paths from the trace, plus the session folder under ~/.claude/projects
  const subDir = path.join(cdir, 'subagents'); fs.mkdirSync(subDir, { recursive: true });
  const found = [];
  for (const a of agents) if (a.outputFile && fs.existsSync(a.outputFile)) found.push(a.outputFile);
  if (session) {
    const walk = (dir, depth) => {
      if (depth > 4) return;
      let ents = []; try { ents = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
      for (const e of ents) {
        const p = path.join(dir, e.name);
        if (e.isDirectory()) { if (depth === 0 || p.includes(session) || e.name === 'subagents') walk(p, depth + 1); }
        else if (p.includes(session) && /\.(jsonl|output)$/.test(e.name)) found.push(p);
      }
    };
    walk(path.join(os.homedir(), '.claude', 'projects'), 0);
  }
  const seen = new Set();
  for (const f of found) {
    const base = path.basename(f);
    if (session && base === `${session}.jsonl`) { fs.copyFileSync(f, path.join(cdir, 'session-transcript.jsonl')); continue; }
    const a = agents.find(x => x.agentId && base.includes(x.agentId));
    const key = a ? a.agentId : base;
    if (seen.has(key)) continue; seen.add(key);
    const dest = path.join(subDir, `${a ? slug(a.description) + '-' : ''}${base.replace(/\.output$/, '.jsonl')}`);
    try { fs.copyFileSync(f, dest); if (a) a.transcript = path.relative(cdir, dest); } catch {}
  }
  for (const a of agents) {
    for (const x of modelsByParent[a.toolUseId] || []) a.models.add(x);
    if (a.transcript) for (const line of readText(path.join(cdir, a.transcript)).split('\n')) {
      try { const t = JSON.parse(line); const mm = (t.message || {}).model; if ((t.type === 'assistant' || (t.message || {}).role === 'assistant') && realModel(mm)) a.models.add(mm); } catch {}
    }
  }
  const mainList = [...modelsMain], subList = [...new Set(agents.flatMap(a => [...a.models]))];
  const requested = process.env.SB_REQUESTED_MODEL || '';
  const modelWarnings = [];
  if (mainList.length > 1) modelWarnings.push(`main agent switched models during the run (fallback?): ${mainList.join(', ')}`);
  if (requested && mainList.length) {
    const matches = x => requested.startsWith('claude-') ? x === requested : x.includes(requested);
    if (!mainList.every(matches)) modelWarnings.push(`requested ${requested} but the main agent ran on ${mainList.join(', ')}`);
  }
  const modelNotes = subList.filter(x => !mainList.includes(x)).length ? [`reviewers ran on ${subList.join(', ')} (main agent: ${mainList.join(', ') || '?'})`] : [];
  agents.forEach((a, i) => {
    const report = a.report || (a.transcript ? lastAssistantText(path.join(cdir, a.transcript)) : '') || '(report not captured)';
    const file = path.join(subDir, `${i + 1}-${slug(a.description)}.md`);
    fs.writeFileSync(file, `# ${a.description}\n\n${report}\n`);
    a.reportFile = path.relative(cdir, file); a.preview = report.split('\n').find(l => l.trim()) || '';
  });
  if (notes.length) fs.writeFileSync(path.join(cdir, 'notifications.md'), notes.join('\n\n---\n\n') + '\n');
  fs.writeFileSync(path.join(cdir, 'final-summary.md'), (result?.result || '(no final summary)') + '\n');

  const out = {
    claude_code_version: init?.claude_code_version || null, model: init?.model || null, session_id: session,
    mcp_servers: (init?.mcp_servers || []).map(s => s.name),
    outcome: result?.subtype || 'no result', is_error: !!result?.is_error, num_turns: result?.num_turns ?? null,
    minutes: typeof result?.duration_ms === 'number' ? +(result.duration_ms / 60000).toFixed(1) : null,
    cost_usd: typeof result?.total_cost_usd === 'number' ? +result.total_cost_usd.toFixed(3) : null,
    subagents: agents.map(a => ({ description: a.description, report_file: a.reportFile, transcript: a.transcript, preview: a.preview, models: [...a.models] })),
    models_main: mainList, models_reviewers: subList, model_warnings: modelWarnings, model_notes: modelNotes,
    tools_main: tally(toolsMain), tools_sub: tally(toolsSub),
    permission_denials: (result?.permission_denials || []).map(d => `${d.tool_name}${d.tool_input?.command ? ': ' + d.tool_input.command : ''}`),
    final_summary: result?.result || '',
  };
  fs.writeFileSync(path.join(cdir, 'trace.json'), JSON.stringify(out, null, 2));
  for (const w of modelWarnings) console.log('Model warning: ' + w);
  for (const n of modelNotes) console.log('Models: ' + n);
}

// ---------------------------------------------------------------- struct <repo> <base> <simp> <out.json>
function stripJava(s) {   // drop comments, string/char/text-block contents
  let out = '', i = 0; const n = s.length;
  while (i < n) {
    const c = s[i], d = s[i + 1];
    if (c === '/' && d === '/') { while (i < n && s[i] !== '\n') i++; continue; }
    if (c === '/' && d === '*') { i += 2; while (i < n && !(s[i] === '*' && s[i + 1] === '/')) i++; i += 2; out += ' '; continue; }
    if (s.startsWith('"""', i)) { i += 3; while (i < n && !s.startsWith('"""', i)) { if (s[i] === '\\') i++; i++; } i += 3; out += '""'; continue; }
    if (c === '"' || c === "'") { i++; while (i < n && s[i] !== c && s[i] !== '\n') { if (s[i] === '\\') i++; i++; } i++; out += c + c; continue; }
    out += c; i++;
  }
  return out.replace(/@[\w$.]+(\s*\([^()]*\))?/g, ' ');
}
const KEYWORDS = new Set('return new throw else case if for while switch catch do try assert yield goto instanceof super this public protected private static final abstract synchronized native default strictfp transient volatile'.split(' '));
const MODS = '(?:(?:public|protected|private|static|final|abstract|synchronized|native|default|strictfp)\\s+)*';
const METHOD_RE = new RegExp(`(?:^|[;{}])\\s*${MODS}(?:<[^;{}()]*?>\\s*)?([\\w$.]+(?:\\s*<[^;{}()]*?>)?(?:\\s*\\[\\s*\\])*)\\s+([\\w$]+)\\s*\\(([^()]*)\\)\\s*(?:throws\\s+[\\w$.,\\s<>]+?)?\\s*[{;]`, 'g');
const CTOR_RE = new RegExp(`(?:^|[;{}])\\s*${MODS}([A-Z][\\w$]*)\\s*\\(([^()]*)\\)\\s*(?:throws\\s+[\\w$.,\\s<>]+?)?\\s*\\{`, 'g');
const CLASS_RE = /\b(class|interface|enum|record)\s+([\w$]+)\s*(?:<[^{]*?>)?\s*(?:\([^)]*\))?\s*(?:extends\s+([\w$.]+))?/g;
function paramTypes(p) {
  const parts = []; let depth = 0, cur = '';
  for (const ch of p) { if (ch === '<') depth++; if (ch === '>') depth--; if (ch === ',' && depth === 0) { parts.push(cur); cur = ''; } else cur += ch; }
  if (cur.trim()) parts.push(cur);
  return parts.map(x => { const t = x.replace(/\bfinal\b/g, ' ').trim().split(/\s+/); return t.slice(0, -1).join('').replace(/\s+/g, ''); }).join(',');
}
function declarations(src) {
  const s = stripJava(src || ''); const methods = [], classes = {};
  let m;
  METHOD_RE.lastIndex = 0;
  while ((m = METHOD_RE.exec(s))) {
    const type = m[1].trim(), name = m[2];
    if (KEYWORDS.has(type) || KEYWORDS.has(name)) continue;
    methods.push(`${name}(${paramTypes(m[3])})`);
    METHOD_RE.lastIndex = m.index + m[0].length - 1;
  }
  CTOR_RE.lastIndex = 0;
  while ((m = CTOR_RE.exec(s))) { if (!KEYWORDS.has(m[1])) methods.push(`${m[1]}(${paramTypes(m[2])}) [constructor]`); CTOR_RE.lastIndex = m.index + m[0].length - 1; }
  CLASS_RE.lastIndex = 0;
  while ((m = CLASS_RE.exec(s))) classes[m[2]] = m[3] || null;
  return { methods, classes };
}
const multisetDiff = (a, b) => { const c = {}; for (const x of b) c[x] = (c[x] || 0) + 1; const out = []; for (const x of a) { if (c[x]) c[x]--; else out.push(x); } return out; };
function struct(repo, base, simp, outFile) {
  const res = { files_changed: 0, lines_added: 0, lines_deleted: 0, net_lines: 0, methods_removed: [], methods_added: [], classes_added: [], classes_removed: [], superclass_changes: [], tests_edited: [] };
  for (const l of (git(repo, 'diff', '--numstat', base, simp) || '').trim().split('\n').filter(Boolean)) {
    const [a, d, f] = l.split('\t'); res.files_changed++;
    if (a !== '-') res.lines_added += +a; if (d !== '-') res.lines_deleted += +d;
    if (/(^|\/)(src\/test|tests?)\/|Tests?\.java$/.test(f)) res.tests_edited.push(f);
  }
  res.net_lines = res.lines_added - res.lines_deleted;
  for (const f of (git(repo, 'diff', '--name-only', base, simp) || '').trim().split('\n').filter(x => x.endsWith('.java'))) {
    const before = declarations(git(repo, 'show', `${base}:${f}`)), after = declarations(git(repo, 'show', `${simp}:${f}`));
    const short = path.basename(f);
    for (const x of multisetDiff(before.methods, after.methods)) res.methods_removed.push(`${short}: ${x}`);
    for (const x of multisetDiff(after.methods, before.methods)) res.methods_added.push(`${short}: ${x}`);
    for (const [c, sup] of Object.entries(before.classes)) {
      if (!(c in after.classes)) res.classes_removed.push(`${short}: ${c}`);
      else if ((after.classes[c] || null) !== sup) res.superclass_changes.push({ class: c, file: short, before: sup || '(none)', after: after.classes[c] || '(none)' });
    }
    for (const c of Object.keys(after.classes)) if (!(c in before.classes)) res.classes_added.push(`${short}: ${c}`);
  }
  fs.writeFileSync(outFile, JSON.stringify(res, null, 2));
}

// ---------------------------------------------------------------- collect <commit_dir>
function rmResult(file) {
  const d = readJSON(file); if (!d) return null;
  const refs = (d.commits || []).flatMap(c => c.refactorings || []);
  const loc = l => l ? `${path.basename(l.filePath)}:${l.startLine}` : '?';
  return { count: refs.length, types: tally(refs.map(r => r.type)), list: refs.map(r => ({ type: r.type, description: r.description, before: loc((r.leftSideLocations || [])[0]), after: loc((r.rightSideLocations || [])[0]) })) };
}
function verdictOf(status, ch) {
  if (status.startsWith('skipped')) return status.replace('skipped-', 'skipped (') + ')';
  if (status === 'timeout') return 'timed out';
  if (status === 'interrupted') return 'interrupted';
  if (status !== 'done' && status !== 'no-changes') return 'failed (' + status + ')';
  if (status === 'no-changes') return 'no changes';
  if (ch.CHECKS !== '1') return 'not checked';
  const bOk = ch.TESTS_B_OK !== '0' && ch.SMOKE_B_OK !== '0', aOk = ch.TESTS_A_OK !== '0' && ch.SMOKE_A_OK !== '0';
  let v = !bOk ? 'baseline already failing' : !aOk ? 'REGRESSION' : 'preserved';
  if (ch.LINT_B === 'pass' && ch.LINT_A === 'FAIL') v += ', fails lint';
  return v;
}
function collect(dir) {
  const meta = readEnv(path.join(dir, 'meta.env')), ch = readEnv(path.join(dir, 'checks.env'));
  const status = readText(path.join(dir, 'status')).trim() || 'unknown';
  const tr = readJSON(path.join(dir, 'claude', 'trace.json'), {});
  const st = readJSON(path.join(dir, 'struct.json'), null);
  const rmU = rmResult(path.join(dir, 'rm', 'upstream.json')), rmS = rmResult(path.join(dir, 'rm', 'simplify.json'));
  const verdict = verdictOf(status, ch);
  const metrics = {
    commit: meta.SHA, short: meta.SHORT, subject: meta.SUBJECT, author: meta.AUTHOR, date: meta.DATE, status, verdict,
    simplify_commit: ch.SIMP || null, branch: ch.BRANCH || null,
    claude: { version: tr.claude_code_version || meta.CLAUDE_VERSION_CLI || null, model: tr.model || null, effort: meta.EFFORT || null,
              main_models: tr.models_main || [], reviewer_models: tr.models_reviewers || [], model_warnings: tr.model_warnings || [],
              minutes: tr.minutes ?? null, cost_usd: tr.cost_usd ?? null,
              turns: tr.num_turns ?? null, subagents: (tr.subagents || []).length, permission_denials: (tr.permission_denials || []).length, mcp_servers: tr.mcp_servers || [] },
    changes: st,
    rm: { upstream: rmU ? { count: rmU.count, types: rmU.types } : null, simplify: rmS ? { count: rmS.count, types: rmS.types } : null },
    checks: { enabled: ch.CHECKS === '1', lint_before: ch.LINT_B || '', lint_after: ch.LINT_A || '', tests_before: ch.TESTS_B || '', tests_after: ch.TESTS_A || '',
              smoke_before: ch.SMOKE_B || '', smoke_after: ch.SMOKE_A || '', modules: ch.MODULES || '', test_filter: ch.PATTERNS || '' },
  };
  fs.writeFileSync(path.join(dir, 'metrics.json'), JSON.stringify(metrics, null, 2));

  const L = [];
  L.push(`# /simplify evaluation: ${meta.SHORT}`, '', `**Commit:** ${meta.SHORT} ${meta.SUBJECT}  `, `**Author:** ${meta.AUTHOR}, ${meta.DATE}  `,
         `**Claude Code:** ${metrics.claude.version || '?'}, model ${metrics.claude.model || '?'}, effort ${meta.EFFORT || 'from settings'}  `, `**Status:** ${status}`, '', '## Verdict', '', verdict, '');
  for (const w of metrics.claude.model_warnings) L.push(`**Model warning:** ${w}`, '');
  if (status.startsWith('skipped')) { fs.writeFileSync(path.join(dir, 'report.md'), L.join('\n') + '\n'); return; }
  if (metrics.checks.enabled && status === 'done') {
    L.push('## Checks', '', '| Check | Before (original commit) | After (/simplify) |', '|---|---|---|',
      `| Lint | ${ch.LINT_B || '-'} | ${ch.LINT_A || '-'} |`, `| Unit tests | ${ch.TESTS_B || '-'} | ${ch.TESTS_A || '-'} |`);
    if (ch.SMOKE_B) L.push(`| Smoke test | ${ch.SMOKE_B} | ${ch.SMOKE_A || '-'} |`);
    L.push('', `Test filter: \`${ch.PATTERNS || 'n/a'}\` in modules \`${ch.MODULES || 'n/a'}\``, '');
  }
  L.push('## What /simplify changed', '');
  if (st && st.files_changed) {
    L.push('```', readText(path.join(dir, 'simplify.stat')).trimEnd(), '```', '');
    if (ch.BRANCH) L.push(`Saved as branch \`${ch.BRANCH}\` (parent: the original commit). See the change with \`git diff ${meta.SHORT} ${ch.BRANCH}\`, or check it out with \`git checkout ${ch.BRANCH}\`.`, '');
    else if (ch.SIMP) L.push(`/simplify commit: \`${ch.SIMP.slice(0, 10)}\` (not saved as a branch; git discards it eventually. Re-create it with \`git branch simplify/${meta.SHORT} ${ch.SIMP}\` while it still exists, or apply \`simplify.diff\`).`, '');
    L.push(`- Lines: +${st.lines_added} / -${st.lines_deleted} (net ${st.net_lines >= 0 ? '+' : ''}${st.net_lines})`);
    L.push(`- Methods removed (${st.methods_removed.length}): ${st.methods_removed.join('; ') || 'none'}`);
    L.push(`- Methods added (${st.methods_added.length}): ${st.methods_added.join('; ') || 'none'}`);
    L.push(`- Superclass changes: ${st.superclass_changes.map(s => `${s.class}: ${s.before} -> ${s.after}`).join('; ') || 'none'}`);
    if (st.classes_added.length || st.classes_removed.length) L.push(`- Classes added: ${st.classes_added.join('; ') || 'none'}; removed: ${st.classes_removed.join('; ') || 'none'}`);
    L.push(`- Test files edited: ${st.tests_edited.join(', ') || 'none'}`, '', '_Method and class counts come from a regex scan of the Java source, so treat them as approximate._', '', 'Full diff: `simplify.diff`', '');
  } else L.push('No changes.', '');
  L.push('## RefactoringMiner', '');
  if (!rmU && !rmS) L.push('Not run.', '');
  for (const [label, r] of [['Upstream commit (what the developer did)', rmU], ['/simplify output', rmS]]) {
    if (!r) continue;
    L.push(`### ${label}: ${r.count} refactoring(s)`, '');
    for (const x of r.list) L.push(`- **${x.type}**: ${x.description} (${x.before} -> ${x.after})`);
    L.push('');
  }
  L.push('## The Claude run', '',
    `- Outcome: ${tr.outcome || '?'}${tr.is_error ? ' (error)' : ''}, ${tr.num_turns ?? '?'} turns, ${tr.minutes ?? '?'} min, estimated cost ${tr.cost_usd != null ? '$' + tr.cost_usd : '?'}`,
    `- Models: main agent ${(tr.models_main || []).join(', ') || '?'}; reviewers ${(tr.models_reviewers || []).join(', ') || '?'}; effort ${meta.EFFORT || 'from settings'}`,
    `- MCP servers loaded: ${(tr.mcp_servers || []).join(', ') || 'none'}`,
    `- Tool calls, main agent: ${tr.tools_main || 'none'}`, `- Tool calls, inside reviewers: ${tr.tools_sub || 'none'}`,
    `- Permission denials (${(tr.permission_denials || []).length}): ${(tr.permission_denials || []).join('; ') || 'none'}`);
  if (ch.CLAUDE_MDS) L.push(`- Instruction files Claude could read: ${ch.CLAUDE_MDS}`);
  L.push('', `### Reviewers (${(tr.subagents || []).length})`, '');
  for (const a of tr.subagents || []) L.push(`- **${a.description}** (${(a.models || []).join(', ') || 'model ?'}): [report](claude/${a.report_file})${a.transcript ? `, [transcript](claude/${a.transcript})` : ''}`);
  L.push('', "### Claude's final summary", '', tr.final_summary || '(none)', '');
  fs.writeFileSync(path.join(dir, 'report.md'), L.join('\n') + '\n');
}

// ---------------------------------------------------------------- summarize <out_dir>
function summarize(out) {
  const batch = readEnv(path.join(out, 'batch.env'));
  const rows = [];
  for (const line of readText(path.join(out, 'commits.txt')).trim().split('\n').filter(Boolean)) {
    const [sha, short] = line.split(' ');
    const m = readJSON(path.join(out, short, 'metrics.json'));
    rows.push(m || { commit: sha, short, subject: '', status: readText(path.join(out, short, 'status')).trim() || 'pending', verdict: 'pending' });
  }
  const cols = ['commit', 'subject', 'date', 'status', 'verdict', 'claude_version', 'model', 'effort', 'main_models', 'reviewer_models', 'model_warnings', 'minutes', 'cost_usd', 'turns', 'subagents', 'permission_denials',
    'files_changed', 'lines_added', 'lines_deleted', 'net_lines', 'tests_edited', 'methods_removed', 'methods_added', 'superclass_changes',
    'rm_upstream_count', 'rm_upstream_types', 'rm_simplify_count', 'rm_simplify_types', 'lint_before', 'lint_after', 'tests_before', 'tests_after', 'smoke_before', 'smoke_after', 'simplify_commit', 'branch', 'report'];
  const val = r => {
    const c = r.changes || {}, k = r.claude || {}, q = r.checks || {}, u = r.rm?.upstream, s = r.rm?.simplify;
    return [r.commit, r.subject, r.date, r.status, r.verdict, k.version, k.model, k.effort, (k.main_models || []).join('; '), (k.reviewer_models || []).join('; '), (k.model_warnings || []).join('; '), k.minutes, k.cost_usd, k.turns, k.subagents, k.permission_denials,
      c.files_changed, c.lines_added, c.lines_deleted, c.net_lines, (c.tests_edited || []).length, (c.methods_removed || []).length, (c.methods_added || []).length,
      (c.superclass_changes || []).map(x => `${x.class}: ${x.before} -> ${x.after}`).join('; '),
      u?.count, u?.types, s?.count, s?.types, q.lint_before, q.lint_after, q.tests_before, q.tests_after, q.smoke_before, q.smoke_after,
      r.simplify_commit, r.branch,
      r.short ? `${r.short}/report.md` : ''];
  };
  const esc = v => { if (v === undefined || v === null) return ''; const t = String(v); return /[",\n]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t; };
  fs.writeFileSync(path.join(out, 'summary.csv'), [cols.join(','), ...rows.map(r => val(r).map(esc).join(','))].join('\n') + '\n');

  const ev = rows.filter(r => r.status === 'done' || r.status === 'no-changes');
  const changed = rows.filter(r => r.status === 'done');
  const count = f => rows.filter(f).length;
  const sum = f => rows.reduce((a, r) => a + (Number(f(r)) || 0), 0);
  const typesAll = changed.flatMap(r => (r.rm?.simplify?.types || '').split(', ').filter(Boolean).flatMap(t => { const m = t.match(/^(.*) x(\d+)$/); return m ? Array(+m[2]).fill(m[1]) : []; }));
  const L = [`# /simplify batch: ${path.basename(batch.REPO || out)}`, '',
    `- Targets: ${batch.TARGETS}${batch.BASE ? ` (base ${batch.BASE})` : ''}${batch.LAST ? `, last ${batch.LAST}` : ''}`,
    `- Claude Code ${batch.CLAUDE_VERSION}, model: ${batch.MODEL}, effort: ${batch.EFFORT}, MCP: ${batch.MCP}, user settings: ${batch.USER_SETTINGS}`,
    `- Checks: ${batch.CHECKS === '1' ? 'lint + unit tests' + (batch.SMOKE === '1' ? ' + smoke test' : '') : 'off'}; RefactoringMiner: ${batch.REFACTORINGMINER}`,
    `- Started: ${batch.STARTED}`, '', '## Totals', '',
    `- Commits selected: ${rows.length}; evaluated: ${ev.length}; skipped: ${count(r => (r.status || '').startsWith('skipped'))}; failed, timed out or interrupted: ${count(r => !['done', 'no-changes', 'pending'].includes(r.status) && !(r.status || '').startsWith('skipped'))}; pending: ${count(r => r.status === 'pending')}`,
    `- /simplify changed code in ${changed.length} of ${ev.length} evaluated commits`,
    `- Behaviour: preserved ${count(r => (r.verdict || '').startsWith('preserved'))}, REGRESSION ${count(r => (r.verdict || '').startsWith('REGRESSION'))}, baseline already failing ${count(r => (r.verdict || '').startsWith('baseline'))}, not checked ${count(r => r.verdict === 'not checked')}`,
    `- Lines changed by /simplify: +${sum(r => r.changes?.lines_added)} / -${sum(r => r.changes?.lines_deleted)}; methods removed ${sum(r => (r.changes?.methods_removed || []).length)}, added ${sum(r => (r.changes?.methods_added || []).length)}`,
    `- RefactoringMiner: ${sum(r => r.rm?.upstream?.count)} refactorings in the upstream commits, ${sum(r => r.rm?.simplify?.count)} in the /simplify outputs${typesAll.length ? ` (${tally(typesAll)})` : ''}`,
    `- Claude: ${sum(r => r.claude?.minutes).toFixed(1)} min in total, estimated cost $${sum(r => r.claude?.cost_usd).toFixed(2)}`,
    `- Models seen: main agent ${[...new Set(rows.flatMap(r => r.claude?.main_models || []))].join(', ') || '-'}; reviewers ${[...new Set(rows.flatMap(r => r.claude?.reviewer_models || []))].join(', ') || '-'}; model warnings in ${count(r => (r.claude?.model_warnings || []).length)} commit(s)`,
    `- Saved branches: ${rows.filter(r => r.branch).length ? rows.filter(r => r.branch).map(r => r.branch).join(', ') : (batch.SAVE_BRANCHES === 'no' ? 'none (run with --save-branches to keep the /simplify commits)' : 'none')}`, '',
    '## Commits', '', '| # | Commit | Subject | Verdict | Lines (+/-) | RM upstream | RM /simplify | Tests before -> after | Cost |', '|---|---|---|---|---|---|---|---|---|'];
  rows.forEach((r, i) => {
    const c = r.changes, link = fs.existsSync(path.join(out, r.short || '', 'report.md')) ? `[${r.short}](${r.short}/report.md)` : (r.short || '');
    L.push(`| ${i + 1} | ${link} | ${(r.subject || '').slice(0, 60).replace(/\|/g, '/')} | ${r.verdict} | ${c && c.files_changed ? `+${c.lines_added}/-${c.lines_deleted}` : '-'} | ${r.rm?.upstream ? r.rm.upstream.count : '-'} | ${r.rm?.simplify ? r.rm.simplify.count : '-'} | ${r.checks?.tests_before ? `${r.checks.tests_before} -> ${r.checks.tests_after || '-'}` : '-'} | ${r.claude?.cost_usd != null ? '$' + r.claude.cost_usd : '-'} |`);
  });
  const regs = rows.filter(r => (r.verdict || '').startsWith('REGRESSION'));
  if (regs.length) { L.push('', '## Regressions', ''); for (const r of regs) L.push(`- [${r.short}](${r.short}/report.md) ${r.subject}: tests ${r.checks?.tests_after}, smoke ${r.checks?.smoke_after || 'n/a'}`); }
  fs.writeFileSync(path.join(out, 'summary.md'), L.join('\n') + '\n');
  console.log(L.join('\n'));
}

if (cmd === 'trace') trace(args[0]);
else if (cmd === 'struct') struct(args[0], args[1], args[2], args[3]);
else if (cmd === 'collect') collect(args[0]);
else if (cmd === 'summarize') summarize(args[0]);
else { console.error('unknown command ' + cmd); process.exit(2); }
NODE
LIB="$OUT/lib/batch_lib.mjs"

# ============================================================================
# Per-commit helpers
# ============================================================================
CLAUDE_PID=""; CUR_WT=""; CUR_DIR=""
on_interrupt() {
  printf '\n%sInterrupted.%s Rerun with --out "%s" to resume.\n' "$Y" "$N" "$OUT"
  if [ -n "$CLAUDE_PID" ]; then kill "$CLAUDE_PID" 2>/dev/null; fi
  if [ -n "$CUR_DIR" ]; then echo interrupted > "$CUR_DIR/status"; fi
  if [ -n "$CUR_WT" ] && [ "$KEEP_WT" -eq 0 ]; then git -C "$REPO" worktree remove --force "$CUR_WT" >/dev/null 2>&1; fi
  exit 130
}
trap on_interrupt INT TERM

# Instruction files Claude Code reads from the worktree and its parents
claude_mds() {
  local d="$1" found=""
  while [ "$d" != "/" ]; do
    for f in CLAUDE.md CLAUDE.local.md .claude/CLAUDE.md; do if [ -f "$d/$f" ]; then found="$found $d/$f"; fi; done
    d="$(dirname "$d")"
  done
  if [ -f "$HOME/.claude/CLAUDE.md" ]; then found="$found $HOME/.claude/CLAUDE.md"; fi
  echo "${found# }"
}

run_claude() {   # $1 = claude dir; sets CLAUDE_RC CLAUDE_SECS TIMED_OUT
  local cdir="$1" t0 e n
  CL_ARGS=(-p "/simplify $PARENT..$SHA" --output-format stream-json --verbose --permission-mode acceptEdits)
  if [ -n "$MODEL" ]; then CL_ARGS+=(--model "$MODEL"); fi
  if [ -n "$EFFORT" ]; then CL_ARGS+=(--effort "$EFFORT"); fi
  if [ -n "$BUDGET" ]; then CL_ARGS+=(--max-budget-usd "$BUDGET"); fi
  if [ "$ALLOW_MCP" -eq 0 ]; then CL_ARGS+=(--strict-mcp-config); fi
  if [ "$NO_USER_SETTINGS" -eq 1 ]; then CL_ARGS+=(--setting-sources "project,local"); fi
  CL_ARGS+=(--allowedTools "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" "Bash(git status *)"
                           "Bash(git rev-parse *)" "Bash(git branch *)" "Bash(git merge-base *)")
  ( cd "$WT" && exec claude "${CL_ARGS[@]}" ) > "$cdir/simplify.jsonl" 2> "$cdir/simplify.stderr" < /dev/null &
  CLAUDE_PID=$!
  t0=$(date +%s); TIMED_OUT=0
  while kill -0 "$CLAUDE_PID" 2>/dev/null; do
    sleep 5
    e=$(( $(date +%s) - t0 ))
    if [ "$e" -ge "$TIMEOUT_SECS" ]; then
      kill "$CLAUDE_PID" 2>/dev/null; sleep 3; kill -9 "$CLAUDE_PID" 2>/dev/null; TIMED_OUT=1; break
    fi
    n="$(grep -o '"type":"tool_use"' "$cdir/simplify.jsonl" 2>/dev/null | wc -l | tr -d ' ')"
    printf '\r  ... /simplify running: %dm%02ds, %s tool calls ' $((e / 60)) $((e % 60)) "$n"
  done
  wait "$CLAUDE_PID" 2>/dev/null; CLAUDE_RC=$?
  CLAUDE_PID=""
  printf '\r%70s\r' ""
  CLAUDE_SECS=$(( $(date +%s) - t0 ))
}

# Maven modules and test-class patterns for the changed Java files (generic: nearest pom.xml + package line)
compute_test_targets() {
  MODULES=""; PATTERNS=""; ROOT_MODULE=0
  [ -f "$WT/pom.xml" ] || return 0
  local f d mod pkg
  while IFS= read -r f; do
    case "$f" in *.java) ;; *) continue ;; esac
    d="$(dirname "$f")"; mod="."
    while [ "$d" != "." ] && [ "$d" != "/" ]; do
      if [ -f "$WT/$d/pom.xml" ]; then mod="$d"; break; fi
      d="$(dirname "$d")"
    done
    if [ "$mod" = "." ]; then ROOT_MODULE=1; else MODULES="$MODULES,$mod"; fi
    pkg="$( (git -C "$REPO" show "$SIMP:$f" 2>/dev/null || git -C "$REPO" show "$SHA:$f" 2>/dev/null) \
           | sed -n 's/^[[:space:]]*package[[:space:]][[:space:]]*\([A-Za-z0-9_.]*\)[[:space:]]*;.*/\1/p' | head -n 1)"
    if [ -n "$pkg" ]; then PATTERNS="$PATTERNS,$(printf '%s' "$pkg" | tr . /)/*Test*.java"; fi
  done <<EOF
$CHANGED_FILES
EOF
  MODULES="$(printf '%s\n' "$MODULES" | tr ',' '\n' | awk 'NF && !s[$0]++' | paste -s -d, -)"
  PATTERNS="$(printf '%s\n' "$PATTERNS" | tr ',' '\n' | awk 'NF && !s[$0]++' | paste -s -d, -)"
  if [ "$ROOT_MODULE" -eq 1 ]; then MODULES=""; fi   # a root-level change: run the whole reactor with the filter
  LINT_GOALS=""
  if grep -q 'formatter-maven-plugin' "$WT/pom.xml"; then LINT_GOALS="$LINT_GOALS formatter:validate"; fi
  if grep -q 'impsort-maven-plugin' "$WT/pom.xml"; then LINT_GOALS="$LINT_GOALS impsort:check"; fi
}

maven_totals() {   # $1 = log -> "run failed errors skipped"
  grep -E '^\[(INFO|WARNING|ERROR)\] Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+$' "$1" \
    | sed -E 's/.*Tests run: ([0-9]+), Failures: ([0-9]+), Errors: ([0-9]+), Skipped: ([0-9]+)$/\1 \2 \3 \4/' \
    | awk '{r+=$1; f+=$2; e+=$3; s+=$4} END {printf "%d %d %d %d", r, f, e, s}'
}

run_phase() {   # $1 = before|after, $2 = revision; sets PH_*
  local phase="$1" rev="$2" ckd="$CUR_DIR/checks" rc totals
  PH_LINT="-"; PH_TESTS="-"; PH_TESTS_OK=1; PH_SMOKE=""; PH_SMOKE_OK=1
  git -C "$WT" checkout -q -f --detach "$rev" >> "$CUR_DIR/worktree.log" 2>&1 || { PH_TESTS="checkout failed"; PH_TESTS_OK=0; return; }

  # Lint first: OpenRefine's build re-sorts imports in place
  if [ -n "$LINT_CMD" ]; then
    if (cd "$WT" && bash -c "$LINT_CMD") > "$ckd/lint-$phase.log" 2>&1; then PH_LINT="pass"; else PH_LINT="FAIL"; fi
  elif [ -n "$LINT_GOALS" ] && [ -n "$MVN" ]; then
    # shellcheck disable=SC2086 # LINT_GOALS holds several goals
    if (cd "$WT" && "$MVN" -B ${MODULES:+-pl "$MODULES"} $LINT_GOALS) > "$ckd/lint-$phase.log" 2>&1; then PH_LINT="pass"; else PH_LINT="FAIL"; fi
  else
    PH_LINT="n/a"
  fi

  if [ -n "$TEST_CMD" ]; then
    (cd "$WT" && bash -c "$TEST_CMD") > "$ckd/tests-$phase.log" 2>&1; rc=$?
    totals="$(maven_totals "$ckd/tests-$phase.log")"
    # shellcheck disable=SC2086
    set -- $totals
    if [ "$1" -gt 0 ]; then PH_TESTS="$1 run, $2 failed, $3 errors"; else PH_TESTS="exit $rc"; fi
    if [ "$rc" -eq 0 ]; then PH_TESTS_OK=1; PH_TESTS="pass ($PH_TESTS)"; else PH_TESTS_OK=0; PH_TESTS="FAIL ($PH_TESTS)"; fi
  elif [ -f "$WT/pom.xml" ] && [ -n "$MVN" ] && [ -n "$PATTERNS" ]; then
    (cd "$WT" && "$MVN" -B ${MODULES:+-pl "$MODULES" -am} clean test -Dtest="$PATTERNS" \
        -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false) > "$ckd/tests-$phase.log" 2>&1; rc=$?
    totals="$(maven_totals "$ckd/tests-$phase.log")"
    # shellcheck disable=SC2086
    set -- $totals
    if [ "$rc" -eq 0 ] && [ "$1" -gt 0 ]; then PH_TESTS="$1 run, $2 failed, $3 errors"; PH_TESTS_OK=1
    elif [ "$rc" -eq 0 ]; then PH_TESTS="no matching tests"; PH_TESTS_OK=1
    elif [ "$1" -eq 0 ]; then PH_TESTS="build failed"; PH_TESTS_OK=0
    else PH_TESTS="$1 run, $2 failed, $3 errors"; PH_TESTS_OK=0; fi
  else
    PH_TESTS="n/a (no Maven tests found; use --test-cmd)"
  fi

  if [ "$SMOKE" -eq 1 ] && [ -x "$WT/refine" ] && [ -f "$SCRIPT_DIR/smoke_test.sh" ]; then
    if OPENREFINE_DIR="$WT" bash "$SCRIPT_DIR/smoke_test.sh" > "$ckd/smoke-$phase.out" 2>&1; then PH_SMOKE_OK=1; else PH_SMOKE_OK=0; fi
    cp "$SCRIPT_DIR/latest-summary.txt" "$ckd/smoke-$phase.txt" 2>/dev/null
    PH_SMOKE="$(grep -o '[0-9]* passed, [0-9]* failed' "$ckd/smoke-$phase.txt" 2>/dev/null | head -n 1)"
    [ -n "$PH_SMOKE" ] || PH_SMOKE="did not complete"
  fi
}

write_checks_env() {
  {
    echo "CHECKS=$DID_CHECKS"; echo "SIMP=${SIMP:-}"; echo "BRANCH=${SAVED_BRANCH:-}"; echo "CLAUDE_RC=${CLAUDE_RC:-}"; echo "CLAUDE_SECS=${CLAUDE_SECS:-}"
    echo "TIMED_OUT=${TIMED_OUT:-0}"; echo "MODULES=${MODULES:-}"; echo "PATTERNS=${PATTERNS:-}"; echo "CLAUDE_MDS=${MDS:-}"
    echo "LINT_B=${B_LINT:-}"; echo "LINT_A=${A_LINT:-}"; echo "TESTS_B=${B_TESTS:-}"; echo "TESTS_A=${A_TESTS:-}"
    echo "TESTS_B_OK=${B_TESTS_OK:-1}"; echo "TESTS_A_OK=${A_TESTS_OK:-1}"
    echo "SMOKE_B=${B_SMOKE:-}"; echo "SMOKE_A=${A_SMOKE:-}"; echo "SMOKE_B_OK=${B_SMOKE_OK:-1}"; echo "SMOKE_A_OK=${A_SMOKE_OK:-1}"
  } > "$CUR_DIR/checks.env"
}

finish_commit() {   # $1 = status
  echo "$1" > "$CUR_DIR/status"
  write_checks_env
  node "$LIB" collect "$CUR_DIR" 2>> "$LOG"
  if [ -n "$CUR_WT" ] && [ "$KEEP_WT" -eq 0 ]; then git -C "$REPO" worktree remove --force "$CUR_WT" >> "$LOG" 2>&1; fi
  CUR_WT=""
  node "$LIB" summarize "$OUT" > /dev/null 2>> "$LOG"
}

save_branch() {   # keep SIMP reachable as ${BRANCH_PREFIX}<short>; never overwrite an existing branch
  local name="${BRANCH_PREFIX}${SHORT}"
  if git show-ref --verify --quiet "refs/heads/$name"; then name="${name}-$(date +%Y%m%d-%H%M%S)"; fi
  if git branch "$name" "$SIMP" >> "$CUR_DIR/worktree.log" 2>&1; then
    SAVED_BRANCH="$name"; ok "Saved as branch $name"
  else
    note "Could not create branch $name (see $SHORT/worktree.log); the result is still in simplify.diff"
  fi
}

evaluate_commit() {   # $1 = sha, $2 = short, $3 = index
  SHA="$1"; SHORT="$2"; CUR_DIR="$OUT/$SHORT"
  SIMP=""; CLAUDE_RC=""; CLAUDE_SECS=""; TIMED_OUT=0; MODULES=""; PATTERNS=""; MDS=""; DID_CHECKS=0; SAVED_BRANCH=""
  B_LINT=""; A_LINT=""; B_TESTS=""; A_TESTS=""; B_TESTS_OK=1; A_TESTS_OK=1; B_SMOKE=""; A_SMOKE=""; B_SMOKE_OK=1; A_SMOKE_OK=1
  mkdir -p "$CUR_DIR"
  local prev subject reason
  prev="$(cat "$CUR_DIR/status" 2>/dev/null)"
  subject="$(git log -1 --format=%s "$SHA")"
  case "$prev" in
    done|no-changes|skipped-*) say "[$3/$TOTAL] $SHORT already evaluated ($prev), skipping"; return ;;
  esac
  {
    echo "SHA=$SHA"; echo "SHORT=$SHORT"; echo "SUBJECT=$subject"
    echo "AUTHOR=$(git log -1 --format=%an "$SHA")"; echo "DATE=$(git log -1 --format=%ad --date=short "$SHA")"
    echo "CLAUDE_VERSION_CLI=$CLAUDE_VERSION"; echo "MODEL_REQUESTED=$MODEL"; echo "EFFORT=${EFFORT:-}"
  } > "$CUR_DIR/meta.env"

  reason="$(skip_reason "$SHA")"
  if [ -n "$reason" ]; then
    say "[$3/$TOTAL] $SHORT $reason: $subject"
    finish_commit "$reason"; return
  fi
  PARENT="$(git rev-parse "$SHA^")"
  step "[$3/$TOTAL] $SHORT $subject"
  mkdir -p "$CUR_DIR/claude" "$CUR_DIR/rm" "$CUR_DIR/checks"
  git show --stat --format='commit %H%nAuthor: %an%nDate:   %ad%n%n    %s%n' "$SHA" > "$CUR_DIR/commit.txt"
  git diff "$PARENT" "$SHA" > "$CUR_DIR/commit.diff"

  WT="$OUT/worktrees/$SHORT-$(date +%H%M%S)"
  if ! git worktree add --detach "$WT" "$SHA" > "$CUR_DIR/worktree.log" 2>&1; then
    bad "git worktree add failed (see $SHORT/worktree.log)"; finish_commit worktree-failed; return
  fi
  CUR_WT="$WT"
  MDS="$(claude_mds "$WT")"

  # 1. /simplify
  run_claude "$CUR_DIR/claude"
  SB_REQUESTED_MODEL="$MODEL" node "$LIB" trace "$CUR_DIR/claude" 2>> "$LOG" | while IFS= read -r w; do note "$w"; done
  if [ "$TIMED_OUT" -eq 1 ]; then bad "/simplify timed out after ${CLAUDE_SECS}s"; finish_commit timeout; return; fi
  if [ "$CLAUDE_RC" -ne 0 ]; then
    bad "/simplify exited with code $CLAUDE_RC (see $SHORT/claude/simplify.stderr)"
    head -n 3 "$CUR_DIR/claude/simplify.stderr" 2>/dev/null | sed 's/^/        | /'
    finish_commit claude-failed; return
  fi
  ok "/simplify finished in $((CLAUDE_SECS / 60))m$((CLAUDE_SECS % 60))s"

  # 2. snapshot its changes as a commit
  git -C "$WT" add -A >> "$CUR_DIR/worktree.log" 2>&1
  local status="done"
  if git -C "$WT" diff --cached --quiet; then
    status=no-changes; SIMP=""; : > "$CUR_DIR/simplify.diff"; : > "$CUR_DIR/simplify.stat"
    note "/simplify made no changes"
  else
    local used_model
    used_model="$(sed -n 's/^ *"model": "\([^"]*\)".*/\1/p' "$CUR_DIR/claude/trace.json" 2>/dev/null | head -n 1)"
    git -C "$WT" -c user.name=simplify-batch -c user.email=simplify-batch@localhost -c commit.gpgsign=false \
      commit -q --no-verify -m "/simplify output for $SHORT: $subject" \
      -m "Claude Code ${CLAUDE_VERSION:-?}, model ${used_model:-?}. Original commit: $SHA. Results: $CUR_DIR" \
      >> "$CUR_DIR/worktree.log" 2>&1
    SIMP="$(git -C "$WT" rev-parse HEAD)"
    if [ "$SAVE_BRANCHES" -eq 1 ]; then save_branch; fi
    git diff "$SHA" "$SIMP" > "$CUR_DIR/simplify.diff"
    git diff --stat "$SHA" "$SIMP" > "$CUR_DIR/simplify.stat"
    ok "$(tail -n 1 "$CUR_DIR/simplify.stat" | sed 's/^ *//')"
  fi

  # 3. RefactoringMiner on the upstream commit and on the /simplify commit
  if [ -n "$RMBIN" ]; then
    if "$RMBIN" -c "$REPO" "$SHA" -json "$CUR_DIR/rm/upstream.json" > "$CUR_DIR/rm/upstream.log" 2>&1 < /dev/null && [ -s "$CUR_DIR/rm/upstream.json" ]; then :; else rm -f "$CUR_DIR/rm/upstream.json"; note "RefactoringMiner failed on the upstream commit (see rm/upstream.log)"; fi
    if [ -n "$SIMP" ]; then
      if "$RMBIN" -c "$REPO" "$SIMP" -json "$CUR_DIR/rm/simplify.json" > "$CUR_DIR/rm/simplify.log" 2>&1 < /dev/null && [ -s "$CUR_DIR/rm/simplify.json" ]; then :; else rm -f "$CUR_DIR/rm/simplify.json"; note "RefactoringMiner failed on the /simplify commit (see rm/simplify.log)"; fi
    fi
  fi

  # 4. structural metrics
  if [ -n "$SIMP" ]; then node "$LIB" struct "$REPO" "$SHA" "$SIMP" "$CUR_DIR/struct.json" 2>> "$LOG"; fi

  # 5. before/after checks
  if [ "$CHECKS" -eq 1 ] && [ -n "$SIMP" ]; then
    DID_CHECKS=1
    CHANGED_FILES="$( (git diff --name-only "$PARENT" "$SHA"; git diff --name-only "$SHA" "$SIMP") | sort -u)"
    compute_test_targets
    run_phase before "$SHA"
    B_LINT="$PH_LINT"; B_TESTS="$PH_TESTS"; B_TESTS_OK="$PH_TESTS_OK"; B_SMOKE="$PH_SMOKE"; B_SMOKE_OK="$PH_SMOKE_OK"
    say "Before: lint $B_LINT | tests $B_TESTS${B_SMOKE:+ | smoke $B_SMOKE}"
    run_phase after "$SIMP"
    A_LINT="$PH_LINT"; A_TESTS="$PH_TESTS"; A_TESTS_OK="$PH_TESTS_OK"; A_SMOKE="$PH_SMOKE"; A_SMOKE_OK="$PH_SMOKE_OK"
    say "After:  lint $A_LINT | tests $A_TESTS${A_SMOKE:+ | smoke $A_SMOKE}"
  fi

  finish_commit "$status"
  local v; v="$(sed -n 's/.*"verdict": "\(.*\)",*$/\1/p' "$CUR_DIR/metrics.json" | head -n 1)"
  case "$v" in REGRESSION*) bad "Verdict: $v" ;; *) ok "Verdict: $v" ;; esac
}

# ============================================================================
# Main loop
# ============================================================================
i=0
while read -r sha short <&3; do
  i=$((i + 1))
  evaluate_commit "$sha" "$short" "$i"
done 3< "$OUT/commits.txt"
CUR_DIR=""

step "Summary"
node "$LIB" summarize "$OUT" | sed -n '/^## Totals/,$p'
printf '\n  Summary: %s/summary.md\n  CSV:     %s/summary.csv\n' "$OUT" "$OUT"
