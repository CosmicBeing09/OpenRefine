# Altitude review

Two findings. In short, the change special-cases a helper that was already correct. Jackson handles the bad indices, and the one new behaviour (null array) is something no caller needs and no sibling method offers.

1. **`modules/core/src/main/java/com/google/refine/util/JSONUtilities.java`, lines 146-149: the index check repeats what Jackson already does.**
   - **Summary:** Jackson's `ArrayNode.get(int)` already returns `null` for a negative or too-large index, so `i < 0 || i >= a.size()` re-checks something Jackson checks. The old `a.get(i) != null` code already returned `def` for those cases, which means the new tests for -1 and 5 pass without the change.
   - **Concrete cost:** It adds code and a misleading comment. It also suggests to readers that `ArrayNode.get` throws on a bad index, which could lead them to add the same guard elsewhere.
   - **More general change:** Make the whole method `return a.path(i).asInt(def);`. `path(i)` returns a "missing" node for a bad index, and that node's `asInt(def)` returns `def`. This uses Jackson's intended missing-value handling in one line.

2. **Same file, line 147: the `a == null` guard is a one-off.**
   - **Summary:** No caller can pass a null array. `ImportingJob.java:157` checks for null before calling, and `ImportingUtilities.java:1040` calls `fileSelectionIndexes.size()` first, so it would fail there before reaching this method. Both callers also loop only over `0..size()-1`, so the index is never out of range in practice.
   - **Concrete cost:** It makes this one method behave differently from its siblings. `getObjectElement` (line 125), `getInt`, `getString`, `getBoolean` and `getObjectList` all throw on a null container. Callers can no longer assume one rule for the whole class, and the new test file locks in that difference.
   - **More general change:** Drop the guard and keep the class's existing rule that callers pass a non-null container. If null-tolerance is genuinely wanted, adopt it for every accessor in `JSONUtilities` together, not one method. Nothing in the current callers calls for that.

The new test file, `main/tests/server/src/test/java/com/google/refine/util/JSONUtilitiesTest.java`, mostly tests behaviour Jackson already provides. Only its null-array test covers new behaviour, and that is the special case from finding 2.
