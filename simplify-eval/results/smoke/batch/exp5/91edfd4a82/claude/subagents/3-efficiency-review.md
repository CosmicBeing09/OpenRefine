# Efficiency review

I found two things worth changing. Both come from the same pattern: every new `Recipe` starts with empty caches, so the next getter runs a full `validate()` again.

1. **`Recipe.java:214`: `avoidInternalColumnCollisions` always calls `renameColumns`, even when `rename` is empty.**
   - **Cost:** When a recipe has internal columns but none of them clash, this still rebuilds every operation through `op.renameColumns(emptyMap)` and returns a new `Recipe` with empty caches. The `getRequiredColumns()` call at `ApplyOperationsCommand.java:110` then runs a full `validate()` again. That re-validates every operation, which for expression-based ones like `ColumnAdditionOperation` means parsing the GREL expression again (`MetaParser.parse`), and redoes the column analysis.
   - **Cheaper:** Add `if (rename.isEmpty()) return this;` before line 214. The recipe keeps its cached sets. The same short-circuit could also go at the top of `Recipe.renameColumns`.

2. **`ApplyOperationsCommand.java:99-110`: `validate()` can run up to 3 times per request.**
   - **Cost:** Run 1 is the explicit `recipe.validate()` at line 99. Run 2 is `getInternalColumns()` at line 105 on the recipe that `renameColumns` returned. Run 3 is `getRequiredColumns()` at line 110 on the recipe that `avoidInternalColumnCollisions` returned. Each run validates every operation (including the GREL parse) and redoes the column analysis. Fix 1 removes run 3 whenever there are no conflicts.
   - **Cheaper:** Beyond fix 1, `renameColumns` could build the new `Recipe` and carry over the renamed `dependencies`/`newColumns`/`internalColumns`, though that is more complex. At minimum, the explicit `validate()` at line 99 adds nothing when a rename follows, except to report errors against the column names the user originally submitted. A comment saying so would help.

Not worth changing:
- **`ApplyOperationsCommand.java:112` and `:121`, repeated `getColumnByName` calls:** each one is a synchronized `HashMap.get` on `_nameToColumn`, so it's already O(1). Building a set first saves nothing.
- **`ApplyOperationsCommand.java:106`, `stream().collect(Collectors.toSet())`:** `new HashSet<>(project.columnModel.getColumnNames())` reads better but costs about the same.
- **`Recipe.java:210`, `String.format` in the dedup loop:** it only runs for conflicting names, a handful of iterations at most.
- **Already there before this diff:** `validate()` calls `op.getColumnsDiff()` twice per operation (lines 87 and 108). Computing it once per loop pass would be cleaner, but the diff didn't introduce it.

The diff adds no long-lived closures.
