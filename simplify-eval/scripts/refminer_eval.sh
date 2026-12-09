#!/usr/bin/env bash
#
# refminer_eval.sh: run RefactoringMiner on a commit and on every /simplify result for it.
#
# For COMMIT it analyses:
#   - the original upstream commit (COMMIT vs its parent), as a baseline
#   - each /simplify run saved in target/simplify-eval/COMMIT-*/ (the /simplify
#     version vs COMMIT)
# Each saved simplify.diff is turned into a real commit inside a scratch git worktree
# so RefactoringMiner can read it. Your own checkout and branches are not touched,
# and the scratch worktree is removed at the end.
#
# Usage (from the OpenRefine folder):
#   bash target/smoke/refminer_eval.sh [COMMIT]
#   COMMIT defaults to dd784b2692. Set RM=/path/to/RefactoringMiner to choose the binary.
#
# Output: target/simplify-eval/refactoringminer-<commit>-<timestamp>/
#   summary.md, plus <analysis>.json (RefactoringMiner output) and <analysis>.log

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${OPENREFINE_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
COMMIT="${1:-dd784b2692}"

if [ -t 1 ]; then B=$'\033[1m'; R=$'\033[31m'; G=$'\033[32m'; N=$'\033[0m'; else B=""; R=""; G=""; N=""; fi
die() { printf '%sERROR%s %s\n' "$R" "$N" "$*" >&2; exit 1; }
step() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }

# ---- preflight --------------------------------------------------------------
cd "$REPO" 2>/dev/null && [ -d .git ] || die "No git checkout at $REPO (set OPENREFINE_DIR)"
command -v node >/dev/null 2>&1 || die "node not found (used to summarise the JSON)"

RMBIN="${RM:-}"
if [ -z "$RMBIN" ]; then
  for c in RefactoringMiner refactoringminer RefactoringMiner.sh; do
    if command -v "$c" >/dev/null 2>&1; then RMBIN="$(command -v "$c")"; break; fi
  done
fi
[ -n "$RMBIN" ] || die "RefactoringMiner not found on PATH (or set RM=/path/to/RefactoringMiner)"

if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then
  jh="$(/usr/libexec/java_home -v 17+ 2>/dev/null || true)"
  if [ -n "$jh" ]; then export JAVA_HOME="$jh"; fi
fi

SHA="$(git rev-parse --verify --quiet "$COMMIT^{commit}")" || die "Unknown commit: $COMMIT"
SHORT="$(git rev-parse --short=10 "$SHA")"
SUBJECT="$(git log -1 --format=%s "$SHA")"
EVAL_DIR="$REPO/target/simplify-eval"
TS="$(date +%Y%m%d-%H%M%S)"
OUT="$EVAL_DIR/refactoringminer-$SHORT-$TS"
WT="$EVAL_DIR/worktrees/rm-$SHORT-$TS"
mkdir -p "$OUT" "$EVAL_DIR/worktrees"

step "Preflight"
echo "  Commit:           $SHORT $SUBJECT"
echo "  RefactoringMiner: $RMBIN"
echo "  Java:             ${JAVA_HOME:-$(command -v java)}"
echo "  Output:           $OUT"

# ---- collect the analyses: upstream commit + one per /simplify run ----------
LIST="$OUT/analyses.tsv"          # name <TAB> commit <TAB> label
printf 'upstream\t%s\tOriginal commit %s (vs its parent)\n' "$SHA" "$SHORT" > "$LIST"

RUNS=()
for d in "$EVAL_DIR/$SHORT"-*/; do
  [ -d "$d" ] || continue
  if [ -s "$d/simplify.diff" ]; then RUNS+=("${d%/}"); fi
done

if [ ${#RUNS[@]} -gt 0 ]; then
  step "Turn each /simplify diff into a commit (scratch worktree)"
  git worktree add --detach "$WT" "$SHA" > "$OUT/worktree.log" 2>&1 || die "git worktree add failed (see $OUT/worktree.log)"
  for d in ${RUNS[@]+"${RUNS[@]}"}; do
    run="$(basename "$d")"
    ver="$(sed -n 's/^\*\*Claude Code:\*\* *\([0-9][0-9.]*\).*/\1/p' "$d/report.md" 2>/dev/null | head -n 1)"
    model="$(sed -n 's/.*model: \([^,]*\),.*/\1/p' "$d/claude-summary.md" 2>/dev/null | head -n 1)"
    label="/simplify, Claude Code ${ver:-?}${model:+, $model} (run $run)"
    git -C "$WT" checkout -q -f --detach "$SHA" >> "$OUT/worktree.log" 2>&1
    if git -C "$WT" apply --index "$d/simplify.diff" >> "$OUT/worktree.log" 2>&1; then
      git -C "$WT" -c user.name=refminer-eval -c user.email=refminer-eval@localhost -c commit.gpgsign=false \
        commit -q --no-verify -m "$label" >> "$OUT/worktree.log" 2>&1
      c="$(git -C "$WT" rev-parse HEAD)"
      printf 'simplify-%s\t%s\t%s\n' "${ver:-unknown}-$run" "$c" "$label" >> "$LIST"
      printf '  %sOK%s    %s -> %s\n' "$G" "$N" "$run" "${c:0:10}"
    else
      printf '  %sFAIL%s  %s: simplify.diff does not apply to %s (skipped)\n' "$R" "$N" "$run" "$SHORT"
    fi
  done
else
  step "No /simplify runs with changes found in $EVAL_DIR/$SHORT-*; analysing the upstream commit only"
fi

# ---- run RefactoringMiner ---------------------------------------------------
step "Run RefactoringMiner"
while IFS="$(printf '\t')" read -r name commit label; do
  json="$OUT/$name.json"; rm -f "$json"
  t0=$(date +%s)
  if "$RMBIN" -c "$REPO" "$commit" -json "$json" > "$OUT/$name.log" 2>&1 < /dev/null && [ -s "$json" ]; then
    printf '  %sOK%s    %s (%ss)\n' "$G" "$N" "$label" $(( $(date +%s) - t0 ))
  else
    printf '  %sFAIL%s  %s (see %s.log)\n' "$R" "$N" "$label" "$name"
    tail -n 5 "$OUT/$name.log" | sed 's/^/        | /'
  fi
done < "$LIST"

# ---- summarise --------------------------------------------------------------
cat > "$OUT/summarise.mjs" <<'NODE'
import fs from 'node:fs';
import path from 'node:path';
const [outDir, title] = process.argv.slice(2);
const rows = fs.readFileSync(path.join(outDir, 'analyses.tsv'), 'utf8').trim().split('\n').map(l => l.split('\t'));
const md = [`# RefactoringMiner: ${title}`, ''];
const overview = ['| Analysis | Refactorings | Types |', '|---|---|---|'];
const details = [];
const loc = l => l ? `${l.filePath.split('/').slice(-1)[0]}:${l.startLine}` : '?';
for (const [name, commit, label] of rows) {
  const file = path.join(outDir, `${name}.json`);
  let refs = null;
  try {
    const data = JSON.parse(fs.readFileSync(file, 'utf8'));
    refs = (data.commits || []).flatMap(c => c.refactorings || []);
  } catch { /* missing or unreadable JSON */ }
  if (refs === null) {
    overview.push(`| ${label} | error | see \`${name}.log\` |`);
    details.push(`## ${label}`, '', `Commit \`${commit.slice(0, 10)}\`: RefactoringMiner produced no readable JSON (see \`${name}.log\`).`, '');
    continue;
  }
  const counts = {};
  for (const r of refs) counts[r.type] = (counts[r.type] || 0) + 1;
  const types = Object.entries(counts).sort((a, b) => b[1] - a[1]).map(([t, n]) => `${t} x${n}`).join(', ') || 'none';
  overview.push(`| ${label} | ${refs.length} | ${types} |`);
  details.push(`## ${label}`, '', `Commit \`${commit.slice(0, 10)}\`: ${refs.length} refactoring(s) detected.`, '');
  for (const r of refs) {
    details.push(`- **${r.type}**: ${r.description}`);
    details.push(`  - before: ${loc((r.leftSideLocations || [])[0])}, after: ${loc((r.rightSideLocations || [])[0])}`);
  }
  details.push('');
}
md.push(...overview, '', ...details);
fs.writeFileSync(path.join(outDir, 'summary.md'), md.join('\n') + '\n');
console.log(md.join('\n'));
NODE

step "Results"
node "$OUT/summarise.mjs" "$OUT" "$SHORT $SUBJECT"

# ---- clean up the scratch worktree ------------------------------------------
if [ -d "$WT" ]; then git worktree remove --force "$WT" >> "$OUT/worktree.log" 2>&1; fi
printf '\nSummary: %s/summary.md\n' "$OUT"
