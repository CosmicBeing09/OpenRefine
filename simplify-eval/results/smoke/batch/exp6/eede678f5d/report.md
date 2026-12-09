# /simplify evaluation: eede678f5d

**Commit:** eede678f5d Wikibase: Skip quantity amounts with extreme exponents  
**Author:** Arne Malaka, 2026-09-20  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

preserved

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | pass |
| Unit tests | 204 run, 0 failed, 0 errors | 204 run, 0 failed, 0 errors |
| Smoke test | 17 passed, 0 failed | 17 passed, 0 failed |

Test filter: `org/openrefine/wikibase/schema/*Test*.java` in modules `extensions/wikibase`

## What /simplify changed

```
 .../src/org/openrefine/wikibase/schema/WbQuantityExpr.java | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)
```

Saved as branch `simplify/eede678f5d` (parent: the original commit). See the change with `git diff eede678f5d simplify/eede678f5d`, or check it out with `git checkout simplify/eede678f5d`.

- Lines: +10 / -4 (net +6)
- Methods removed (0): none
- Methods added (0): none
- Superclass changes: none
- Test files edited: none

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 0 refactoring(s)


### /simplify output: 2 refactoring(s)

- **Extract Variable**: Extract Variable scale : int in method public evaluate(ctxt ExpressionContext) : QuantityValue from class org.openrefine.wikibase.schema.WbQuantityExpr (WbQuantityExpr.java:95 -> WbQuantityExpr.java:100)
- **Extract Attribute**: Extract Attribute private MAX_ABS_SCALE : int in class org.openrefine.wikibase.schema.WbQuantityExpr (WbQuantityExpr.java:95 -> WbQuantityExpr.java:52)

## The Claude run

- Outcome: success, 6 turns, 0.3 min, estimated cost $0.818
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Bash x4, Agent x4, Edit x2, Read x1
- Tool calls, inside reviewers: Bash x6, Read x1
- Permission denials (1): Bash: mvn -q -o -pl extensions/wikibase -am test -Dtest=WbQuantityExprTest -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false 2>&1 | tail -30

### Reviewers (4)

- **Reuse review of diff** (claude-opus-5-5): [report](claude/subagents/1-reuse-review-of-diff.md), [transcript](claude/subagents/reuse-review-of-diff-af6309c69f64d235a.jsonl)
- **Simplification review of diff** (claude-opus-5-5): [report](claude/subagents/2-simplification-review-of-diff.md), [transcript](claude/subagents/simplification-review-of-diff-a78db5dc666b1edf4.jsonl)
- **Efficiency review of diff** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review-of-diff.md), [transcript](claude/subagents/efficiency-review-of-diff-a313af6b644bf7fc8.jsonl)
- **Altitude review of diff** (claude-opus-5-5): [report](claude/subagents/4-altitude-review-of-diff.md), [transcript](claude/subagents/altitude-review-of-diff-a716e1313ce451af2.jsonl)

### Claude's final summary

The code was already clean apart from one small cleanup, which I've applied. I haven't run the tests: the Maven command needed your approval, which wasn't given.

**Fixed (in `WbQuantityExpr.java`):**
- **Magic number:** `1000` was written twice inline. It's now a named constant `MAX_ABS_SCALE` with a comment explaining why it exists, and `scale()` is read once into a local. I kept the two-sided comparison on purpose: `Math.abs(Integer.MIN_VALUE)` stays negative, so writing it as `Math.abs(scale) > MAX` would let an input like `"1E+2147483648"` through. Behavior is unchanged.

**Skipped:**
- **Throwing `NumberFormatException` to reach the catch block:** the reviewer judged it acceptable. Pulling the warning-and-skip code into a helper only pays off if more checks like this get added.
- **Using Wikibase's own size limit instead of 1000:** the altitude reviewer thinks Wikibase rejects amounts longer than about 127 characters, but couldn't confirm it. If that's right, amounts that pass this guard could still fail later at upload. Checking that would change intended behavior and needs the limit confirmed first, so I left it out.
- **Reparsing `new BigDecimal("0.5")` on every row (line 102):** this was there before the change and is outside the diff.

**No changes needed:**
- **Reuse:** nothing in the codebase already does this check.
- **Efficiency:** the guard costs almost nothing.
- **Altitude:** this is the only place user-typed amounts are parsed and expanded, so the guard is at the right depth.

To check the edit, run: `mvn -pl extensions/wikibase -am test -Dtest=WbQuantityExprTest -Dsurefire.failIfNoSpecifiedTests=false`, then `./refine lint`. The change is uncommitted.

