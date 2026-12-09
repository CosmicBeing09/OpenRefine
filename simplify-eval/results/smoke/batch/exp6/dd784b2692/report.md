# /simplify evaluation: dd784b2692

**Commit:** dd784b2692 Don't escape backslashes for TSV export. Fixes #7704 (#7711)  
**Author:** Tom Morris, 2026-10-10  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

preserved

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | pass |
| Unit tests | 47 run, 0 failed, 0 errors | 47 run, 0 failed, 0 errors |
| Smoke test | 17 passed, 0 failed | 17 passed, 0 failed |

Test filter: `com/google/refine/exporters/*Test*.java` in modules `main`

## What /simplify changed

```
 .../com/google/refine/exporters/CsvExporter.java   | 52 +++++++++++-----------
 .../google/refine/exporters/TsvExporterTests.java  |  2 -
 2 files changed, 27 insertions(+), 27 deletions(-)
```

Saved as branch `simplify/dd784b2692` (parent: the original commit). See the change with `git diff dd784b2692 simplify/dd784b2692`, or check it out with `git checkout simplify/dd784b2692`.

- Lines: +27 / -27 (net +0)
- Methods removed (1): CsvExporter.java: writeChar(char)
- Methods added (0): none
- Superclass changes: none
- Test files edited: main/tests/server/src/com/google/refine/exporters/TsvExporterTests.java

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 1 refactoring(s)

- **Rename Method**: Rename Method public exportTsvWithComma() : void renamed to public exportTsvWithTab() : void in class com.google.refine.exporters.TsvExporterTests (TsvExporterTests.java:133 -> TsvExporterTests.java:134)

### /simplify output: 3 refactoring(s)

- **Extract Variable**: Extract Variable escapeChar : char in method public export(project Project, params Properties, engine Engine, writer Writer) : void from class com.google.refine.exporters.CsvExporter (CsvExporter.java:113 -> CsvExporter.java:112)
- **Inline Method**: Inline Method private writeChar(c char) : void inlined to public write(cbuf char[], off int, len int) : void in class com.google.refine.exporters.CsvExporter.DoubleBackslashFilterWriter (CsvExporter.java:211 -> CsvExporter.java:192)
- **Extract Variable**: Extract Variable end : int in method public write(cbuf char[], off int, len int) : void from class com.google.refine.exporters.CsvExporter.DoubleBackslashFilterWriter (CsvExporter.java:187 -> CsvExporter.java:197)

## The Claude run

- Outcome: success, 12 turns, 0.9 min, estimated cost $1.398
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Bash x6, Edit x5, Agent x4, Read x2
- Tool calls, inside reviewers: Bash x8, Read x6
- Permission denials (3): Bash: J=$(ls ~/.m2/repository/com/univocity/univocity-parsers/*/univocity-parsers-*.jar | grep -v sources | tail -1); echo $J; ls $(dirname $J); javap -p -classpath "$J" com.univocity.parsers.tsv.TsvWriter | head -40; Bash: ls ~/.m2/repository/com/univocity/univocity-parsers/; Bash: mvn -o -q -pl main -am -Dtest='TsvExporterTests,CsvExporterTests' -Dsurefire.failIfNoSpecifiedTests=false -DskipTests=false -Djacoco.skip=true test 2>&1 | tail -40

### Reviewers (4)

- **Reuse review of diff** (claude-opus-5-5): [report](claude/subagents/1-reuse-review-of-diff.md), [transcript](claude/subagents/reuse-review-of-diff-a3ca4cda87171ae53.jsonl)
- **Simplification review of diff** (claude-opus-5-5): [report](claude/subagents/2-simplification-review-of-diff.md), [transcript](claude/subagents/simplification-review-of-diff-a9fe7dbbd4a5401e6.jsonl)
- **Efficiency review of diff** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review-of-diff.md), [transcript](claude/subagents/efficiency-review-of-diff-ab181710a2296932d.jsonl)
- **Altitude review of diff** (claude-opus-5-5): [report](claude/subagents/4-altitude-review-of-diff.md), [transcript](claude/subagents/altitude-review-of-diff-ad5c530b20d437e1b.jsonl)

### Claude's final summary

I applied the cleanups from the four reviewers, but none of it has been compiled or tested. Maven needed permission I didn't have, so `TsvExporterTests`/`CsvExporterTests` and `./refine lint` still need running. The changes are uncommitted in the working tree.

**What I changed**
- **Speed (`CsvExporter.java`, `DoubleBackslashFilterWriter`):** the filter was writing every character of the export with a separate unbuffered write call, even when the data had no backslashes. It now passes each run of ordinary characters through in one call and only does extra work at backslashes. The output should be the same as before.
- **Duplicated code in the filter:** the two copy-pasted loops for strings and character arrays now share one routine, and the separate `writeChar` method is gone.
- **Line-separator check:** it now uses `indexOf(escapeChar)` instead of creating a one-character string, and the error message shows the escape character it actually checked rather than a hard-coded `\`.
- **Stale comment:** removed `// Ignore and keep options null.`. `options` is never null there, and the error is now logged rather than ignored.
- **`TsvExporterTests.exportTsvWithBackslashLineSeparator`:** removed the setup that set a cell's value, since the exception is thrown before any rows are read.

**What I skipped**
- **Replacing the filter entirely:** the altitude reviewer suggested dropping univocity's `TsvWriter` for TSV and writing rows directly, escaping only tab, newline and carriage return. That would remove the filter and the new restriction on line separators. I didn't do it because the sandbox wouldn't let me read the library to confirm that its writer does nothing else we'd lose. It's the better long-term fix if someone can check that.
- **Import and export now disagree on TSV escaping:** the TSV importer (`SeparatorBasedImporter.java`) still treats `\` as an escape character. A cell like `C:\new` now exports unchanged, but re-importing it splits it at the `\n`. That's a design decision, and the existing TODO about an escaping setting points at it.
- **Inlining `DEFAULT_FORMAT`:** low value, and the code predates this change.
- **Reuse:** no existing helper or setting was found. That reviewer couldn't run Bash either, so its claim about univocity is unverified.

