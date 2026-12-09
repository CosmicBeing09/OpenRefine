# /simplify evaluation: 4b08a2ae46

**Commit:** 4b08a2ae46 Fix #7330: Make stop words editable via preferences (#7807)  
**Author:** DeepakJaiswar25, 2026-08-05  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

REGRESSION, fails lint

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | FAIL |
| Unit tests | 47 run, 0 failed, 0 errors | build failed |
| Smoke test | 16 passed, 0 failed | 4 passed, 1 failed |

Test filter: `com/google/refine/*Test*.java,com/google/refine/model/recon/*Test*.java,com/google/refine/io/*Test*.java` in modules `modules/core`

## What /simplify changed

```
 .../java/com/google/refine/ProjectManager.java     |  3 +-
 .../refine/model/recon/StandardReconConfig.java    | 45 ++++++++++------------
 .../model/recon/StandardReconConfigTests.java      | 21 ++--------
 3 files changed, 25 insertions(+), 44 deletions(-)
```

Saved as branch `simplify/4b08a2ae46` (parent: the original commit). See the change with `git diff 4b08a2ae46 simplify/4b08a2ae46`, or check it out with `git checkout simplify/4b08a2ae46`.

- Lines: +25 / -44 (net -19)
- Methods removed (0): none
- Methods added (1): StandardReconConfig.java: StopWords(String,Set<String>)
- Superclass changes: none
- Classes added: StandardReconConfig.java: StopWords; removed: none
- Test files edited: modules/core/src/test/java/com/google/refine/model/recon/StandardReconConfigTests.java

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 1 refactoring(s)

- **Replace Attribute With Variable**: Replace Attribute With Variable s_stopWords : Set<String> to stopWords : Set<String> in method protected breakWords(s String) : Set<String> from class com.google.refine.model.recon.StandardReconConfig (StandardReconConfig.java:742 -> StandardReconConfig.java:778)

### /simplify output: 7 refactoring(s)

- **Inline Variable**: Inline Variable words : Set<String> in method public testBreakWordsUsesStopWordsPreference() : void from class com.google.refine.model.recon.StandardReconConfigTests (StandardReconConfigTests.java:686 -> StandardReconConfigTests.java:686)
- **Inline Variable**: Inline Variable words : Set<String> in method public testBreakWordsUsesStopWordsTrimWhitespace() : void from class com.google.refine.model.recon.StandardReconConfigTests (StandardReconConfigTests.java:698 -> StandardReconConfigTests.java:693)
- **Inline Variable**: Inline Variable words : Set<String> in method public testBreakWordsDefaultStopWords() : void from class com.google.refine.model.recon.StandardReconConfigTests (StandardReconConfigTests.java:710 -> StandardReconConfigTests.java:700)
- **Change Attribute Access Modifier**: Change Attribute Access Modifier private to public in attribute public STOPWORDS_PREF_KEY : String from class com.google.refine.model.recon.StandardReconConfig (StandardReconConfig.java:743 -> StandardReconConfig.java:745)
- **Change Attribute Access Modifier**: Change Attribute Access Modifier private to public in attribute public DEFAULT_STOPWORDS_PREF : String from class com.google.refine.model.recon.StandardReconConfig (StandardReconConfig.java:744 -> StandardReconConfig.java:746)
- **Change Attribute Type**: Change Attribute Type cachedStopWords : Set<String> to cachedStopWords : StopWords in class com.google.refine.model.recon.StandardReconConfig (StandardReconConfig.java:746 -> StandardReconConfig.java:752)
- **Change Variable Type**: Change Variable Type cached : Set<String> to cached : StopWords in method protected getStopWords() : Set<String> from class com.google.refine.model.recon.StandardReconConfig (StandardReconConfig.java:755 -> StandardReconConfig.java:757)

## The Claude run

- Outcome: success, 12 turns, 0.9 min, estimated cost $1.167
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Bash x7, Edit x6, Agent x4, Read x3
- Tool calls, inside reviewers: Bash x11, Read x2
- Permission denials (2): Bash: cd modules/core && mvn -q -o test -Dtest='StandardReconConfigTests,FileProjectManagerTests' -Dsurefire.failIfNoSpecifiedTests=false -Djacoco.skip=true 2>&1 | tail -30; Bash: mvn -q -o -pl modules/core test -Dtest='StandardReconConfigTests,FileProjectManagerTests' -Dsurefire.failIfNoSpecifiedTests=false -Djacoco.skip=true

### Reviewers (4)

- **Reuse review** (claude-opus-5-5): [report](claude/subagents/1-reuse-review.md), [transcript](claude/subagents/reuse-review-a401a4f723605064c.jsonl)
- **Simplification review** (claude-opus-5-5): [report](claude/subagents/2-simplification-review.md), [transcript](claude/subagents/simplification-review-a94f9074b56a80ae0.jsonl)
- **Efficiency review** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review.md), [transcript](claude/subagents/efficiency-review-a43141d6e70c01109.jsonl)
- **Altitude review** (claude-opus-5-5): [report](claude/subagents/4-altitude-review.md), [transcript](claude/subagents/altitude-review-a4ad0d0c39e27c97f.jsonl)

### Claude's final summary

I applied the cleanups from all four reviews, but I couldn't compile or run the tests: both Maven commands were blocked for approval. So none of this is built or tested yet. Next steps are `./refine lint`, then `StandardReconConfigTests` and `FileProjectManagerTests`.

**Fixed:**
1. **Default written in two places** (raised by reuse, simplification and altitude): `STOPWORDS_PREF_KEY` and `DEFAULT_STOPWORDS_PREF` are now public on `StandardReconConfig`, and `ProjectManager.preparePreferenceStore` uses them instead of repeating `"stopwords"` and `"the,a,and,of,on,in,at,by"`.
2. **Two cache fields that only work as a pair** (simplification and efficiency): the two `volatile` fields are now one field holding a small record of the preference string and its parsed set. It's set in a single write, so a reader can't see the string from one update and the set from another.
3. **Wordy preference read**: the get, the ternary and the null check are now one `Objects.toString(prefs.get(KEY), DEFAULT)` call.
4. **Set built then copied**: the loop that filled a `HashSet` before `Set.copyOf` is now one stream ending in `Collectors.toUnmodifiableSet()`.
5. **Tests**: each test had `contains` checks that repeated what its `assertEquals(Set.of(...))` already proves, so I removed them. Two tests also created a `StandardReconConfigStub` just to call the static `breakWords`; they now call it directly. The three tests went from about 35 lines to 15.

`StandardReconConfig.java` went from 30 lines to 23 in this section, and the whole change is 25 lines added, 44 removed.

**Skipped:**
- **Removing the default from `preparePreferenceStore`** (altitude): the altitude review argued the default should be applied only where it's read, as other settings do. But this commit seeds it so that it shows up in the Preferences page and can be edited there, so removing it would change intended behaviour.
- **Every project also gets an unused copy of `stopwords`** (altitude): this comes from `ProjectMetadata.preparePreferenceStore` calling the workspace version, which predates this diff. Fixing it means changing code outside the diff.
- **Dropping the cache entirely** (simplification): parsing every time would be fine for an 8-word string, but the single-field cache is cheap and keeps the current behaviour.
- **Reading stop words once per `wordDistance` instead of twice** (efficiency): the second read costs about one map lookup per cell, too small to be worth changing.
- **Recompiling the `split("\\s+")` regex on every call** (efficiency): that line was already there before this diff.
- **Merging the three tests into one data-driven test** (simplification): they're short enough now that it wouldn't help much.
- **Third copy of the default in `FileProjectManagerTests`'s expected JSON**: tests that check saved output normally spell out the literal value.

