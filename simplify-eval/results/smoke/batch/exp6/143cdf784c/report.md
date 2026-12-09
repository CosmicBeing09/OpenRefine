# /simplify evaluation: 143cdf784c

**Commit:** 143cdf784c Wikibase: Clean up unused constants and dead code in ItemRequiresScrutinizer (#7895)  
**Author:** Devansh Patel, 2026-09-09  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

preserved

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | pass |
| Unit tests | 112 run, 0 failed, 0 errors | 112 run, 0 failed, 0 errors |
| Smoke test | 17 passed, 0 failed | 17 passed, 0 failed |

Test filter: `org/openrefine/wikibase/qa/scrutinizers/*Test*.java` in modules `extensions/wikibase`

## What /simplify changed

```
 .../wikibase/module/langs/translation-en.json      |  6 ---
 .../qa/scrutinizers/ItemRequiresScrutinizer.java   | 51 ++++++++--------------
 2 files changed, 19 insertions(+), 38 deletions(-)
```

Saved as branch `simplify/143cdf784c` (parent: the original commit). See the change with `git diff 143cdf784c simplify/143cdf784c`, or check it out with `git checkout simplify/143cdf784c`.

- Lines: +19 / -38 (net -19)
- Methods removed (0): none
- Methods added (0): none
- Superclass changes: none
- Test files edited: none

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 1 refactoring(s)

- **Rename Method**: Rename Method public testExistingItemTrigger() : void renamed to public testExistingItemDoesNotTriggerWarning() : void in class org.openrefine.wikibase.qa.scrutinizers.ItemRequiresScrutinizerTest (ItemRequiresScrutinizerTest.java:44 -> ItemRequiresScrutinizerTest.java:44)

### /simplify output: 2 refactoring(s)

- **Extract Variable**: Extract Variable type : String in method public scrutinizeStatementEdit(update StatementEntityEdit) : void from class org.openrefine.wikibase.qa.scrutinizers.ItemRequiresScrutinizer (ItemRequiresScrutinizer.java:108 -> ItemRequiresScrutinizer.java:99)
- **Extract Variable**: Extract Variable hasSuggestedValue : boolean in method public scrutinizeStatementEdit(update StatementEntityEdit) : void from class org.openrefine.wikibase.qa.scrutinizers.ItemRequiresScrutinizer (ItemRequiresScrutinizer.java:108 -> ItemRequiresScrutinizer.java:107)

## The Claude run

- Outcome: success, 7 turns, 0.5 min, estimated cost $1.323
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Bash x6, Agent x4, Edit x3, Read x1
- Tool calls, inside reviewers: Bash x16, Read x2
- Permission denials (2): Bash: python3 -c "import json;json.load(open('extensions/wikibase/module/langs/translation-en.json'))" && echo JSON_OK; mvn -o -q -pl extensions/wikibase test -Dtest=ItemRequiresScrutinizerTest,PreviewWikibaseSchemaCommandTest -Dsurefire.failIfNoSpecifiedTests=false 2>&1 | tail -30; Bash: mvn -o -q -pl extensions/wikibase test -Dtest=ItemRequiresScrutinizerTest,PreviewWikibaseSchemaCommandTest -Dsurefire.failIfNoSpecifiedTests=false

### Reviewers (4)

- **Reuse review** (claude-opus-5-5): [report](claude/subagents/1-reuse-review.md), [transcript](claude/subagents/reuse-review-a4c4b9bec673c45ac.jsonl)
- **Simplification review** (claude-opus-5-5): [report](claude/subagents/2-simplification-review.md), [transcript](claude/subagents/simplification-review-a84f03b1042558bfc.jsonl)
- **Efficiency review** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review.md), [transcript](claude/subagents/efficiency-review-aa69d15a5ed0fe699.jsonl)
- **Altitude review** (claude-opus-5-5): [report](claude/subagents/4-altitude-review.md), [transcript](claude/subagents/altitude-review-a939ae87574e774e1.jsonl)

### Claude's final summary

I've applied three cleanups but haven't tested them. The permission prompt blocked both the Maven test run and the JSON check, and I haven't run `./refine lint` either.

**Fixed:**
1. **Duplicate warning code** (`ItemRequiresScrutinizer.java:99-118`): removing the existing-item branches left two almost identical warning-building blocks. Now the branches only pick the warning type (or `continue`) and the warning is built once. It also uses the `itemList` local consistently instead of mixing it with `constraint.itemList`.
2. **Manual map filling** (`ItemRequiresScrutinizer.java:84-91`): the `containsKey`/`get`/`new HashSet`/`put` steps are replaced by one `computeIfAbsent(...).add(...)` call.
3. **Unused translation strings** (`translation-en.json`): I removed the 6 `warnings-messages/existing-item-requires-*` title/body keys. Nothing can produce those warning types any more, so nothing can show these strings. The other 8 language files still have them; normally Weblate drops them after the English ones are gone.

**Skipped:**
- **`PreviewWikibaseSchemaCommandTest.testWarningData`**: it asserts that the removed `existing-item-requires-*` IDs never appear, so it now always passes. Fixing it means deciding what the test should check, which is beyond this cleanup.
- **Caching constraints per property:** this is the pattern `FormatScrutinizer._patterns` uses. The slowness was already there before this diff.
- **Reusing `EditScrutinizer.findValues`** in the `ItemRequiresConstraint` constructor, and sharing the map-building code with `ConflictsWithScrutinizer`: both predate this diff and fall outside the changed lines.
- **Renaming the remaining `newItem*` constants:** their strings are translation keys and warning IDs, so a rename would touch every translation file.
- **A test checking translation keys against warning types:** it would catch this kind of leftover next time, but it's a separate piece of work.

To verify, run `./refine lint` and then `mvn -pl extensions/wikibase test -Dtest=ItemRequiresScrutinizerTest,PreviewWikibaseSchemaCommandTest`.

