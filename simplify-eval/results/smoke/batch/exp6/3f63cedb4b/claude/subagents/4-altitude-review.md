# Altitude review

The fix works around the symptom instead of fixing the cause. The real bug is in GREL string-literal serialization, and it is a one-line fix. The new helper covers only 4 of the 8 places that re-serialize expressions on rename, so expressions that reference a renamed column are still corrupted, and the new tests assert that corrupted output as correct.

1. **Root cause is not addressed.** `modules/grel/src/main/java/com/google/refine/grel/Scanner.java:86-88`
   - `StringToken.fullSource()` rebuilds the literal as `delimiter + text + delimiter`, but `text` has already been unescaped (lines 202-216). So `"\\\\"` becomes `"\\"`, which loses one backslash per round-trip. `"a\"b"` becomes `"a"b"`, which no longer parses, and `\n` becomes a raw newline. `LiteralExpr` (line 50ff) already keeps `_source` and returns itself from `renameColumnDependencies`, so this token is the only lossy step.
   - **Cost:** any literal with escapes is still corrupted whenever a real rename happens.
   - **Recommendation:** have `fullSource()` return the raw slice of `_text` between `start` and `end` (the Token already holds both). About one line, low risk, and it fixes every caller at once.

2. **The new tests lock in the bug.**
   - Locations: `MassOperationTests.testRenameWithEscapedBackslashAndDependentColumnRename`, and the tests of the same name in `ColumnAdditionOperationTests` and `ColumnAdditionByFetchingURLsOperationTests`.
   - They assert that `"\\\\"` (two backslashes) becomes `"\\"` (one backslash) after a dependent rename.
   - **Cost:** the data corruption is now the expected result, so the root-cause fix will fail these tests.
   - **Recommendation:** fix the Scanner and change these assertions to expect the original literal.

3. **Facet expressions still use the old pattern.**
   - Locations in `modules/core/src/main/java/com/google/refine/browsing/facets/`: `ListFacet.java:163-165`, `RangeFacet.java:159-161`, `TimeRangeFacet.java:136-138`, `ScatterplotFacet.java:211-221`.
   - Every operation's `getEngineConfig().renameColumnDependencies(...)` goes through these, and so does `RenameColumnCommand.java:96`.
   - **Cost:** facet expressions with escapes are still mangled on any rename, including in the 4 "fixed" operations.
   - **Recommendation:** the Scanner fix (#1) covers these with no extra code. Copying the helper into each facet instead would be about 5 more patches, still incomplete.

4. **The base-column exclusion is a special case with a side effect.** `main/src/com/google/refine/operations/ExpressionRenamingUtils.java:66`
   - When only the base column is renamed, the rewrite is skipped. If the expression names the base column directly, e.g. `cells["foo"].value` with `foo` renamed to `foo2`, the old name stays in place.
   - **Cost:** the expression is left pointing at the old column name. This only exists to avoid the lossy serializer.
   - **Recommendation:** once #1 is fixed, delete `ExpressionRenamingUtils` and go back to plain `renameColumnDependencies` + `getFullSource()`. Optionally, have the parent AST nodes return `this` when none of their children changed, which keeps the user's formatting on no-op renames. That is a small, mechanical change across about 7 AST classes.

5. **The identity-rename filter is fine but only hides the bug.** `main/src/com/google/refine/commands/history/ApplyOperationsCommand.java:96-99`
   - Filtering out renames like `bar` → `bar` is a reasonable cheap optimization.
   - **Cost:** it hides the serializer bug only for no-op renames, so the bug looked fixed when it isn't.
   - **Recommendation:** keep the filter, but don't count it as the fix.
