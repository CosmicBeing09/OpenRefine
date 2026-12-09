I simplified the reviewed code. However, the cause of the backslash problem is in GREL's string serializer, which is outside this diff, so the fix itself only covers part of the problem. Nothing has been compiled or tested: running Maven needed approval I didn't have. Please run `./refine lint` and the four affected test classes (`MassOperationTests`, `ColumnAdditionOperationTests`, `ColumnAdditionByFetchingURLsOperationTests`, `ApplyOperationsCommandTests`) before committing. The changes are uncommitted.

## Fixed

- **`ExpressionRenamingUtils.java`**:
  - The base-column parameter is now a plain `String`. All four callers always passed a value, so the `Optional` and its never-used empty branch are gone.
  - The three small private helpers are folded into one check inside `renameExpressionIfNeeded`.
  - Added a javadoc saying that an empty result means the expression couldn't be parsed or renamed.
- **The four `renameColumns()` methods** (`MassEditOperation`, `TextTransformOperation`, `ColumnAdditionOperation`, `ColumnAdditionByFetchingURLsOperation`): the repeated "check empty, then `.get()`" code is replaced with `.map(expr -> new Op(...)).orElse(this)`.
- **`ApplyOperationsCommand.java:96`**: the stream that rebuilt the renames map is replaced with `renames.entrySet().removeIf(...)`. This edits the map Jackson already produced, with no copy, and keeps the request's key order, which the old `HashMap` copy lost.

## Skipped

- **The real cause is in `modules/grel/.../Scanner.java:86-88`.** `StringToken.fullSource()` rebuilds a string from text that has already had its escapes removed. So `"\\\\"` comes back as `"\\"`, `"a\"b"` comes back as text that no longer parses, and `\n` becomes a real newline.
  - The new helper only avoids re-serializing when no other column is renamed. When one is, the corruption still happens, and the new `...EscapedBackslashAndDependentColumnRename` tests assert that corrupted output as correct.
  - Facet expressions in `ListFacet`, `RangeFacet`, `TimeRangeFacet` and `ScatterplotFacet` go through the same serializer and get none of the new protection.
  - The better fix is to have `fullSource()` return the original source text between the token's `start` and `end`, which is about one line. Then the tests would expect the original literal back, and `ExpressionRenamingUtils` could probably be deleted. I left this alone because it's in another module and would flip the new tests' expected values.
- **Moving the helper into `modules/core` so the facets can use it**: this becomes unnecessary once the Scanner is fixed, and it would mean editing files well outside this diff.
- **Identity renames are filtered both in the command and in the helper**: I kept both. The command's filter lets an all-identity rename skip `recipe.renameColumns()` entirely, and the helper still protects any other caller.
- **The expression is parsed twice (once in `getColumnDependenciesWithoutEngine`, once in the helper)**: the cost is tiny and removing it would mean changing the helper's signature for little benefit.
- **Skipping the rewrite when only the base column is renamed**: an expression like `cells["foo"].value` whose base column `foo` is renamed keeps the old name. That's a behaviour question for `/code-review`, not a cleanup.

The efficiency review found nothing that needed changing, and every remaining import is still used.
