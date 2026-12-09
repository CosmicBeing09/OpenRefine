# Altitude review

Overall the depth is about right. The internal-column renaming sits in `Recipe`, and `ApplyOperationsCommand` is the only place that applies a recipe to a project. I grepped for `new Recipe(`, `getRequiredColumns`, `getNewColumns` and `Recipe.renameColumns`: `GetColumnDependenciesCommand` only reads `getRequiredColumns`/`getNewColumns` for the mapping dialog, and none of the other `renameColumns` hits apply a recipe. So no caller is left out today. The issues are about where the checks live.

1. **`ApplyOperationsCommand.java:104-125`: the rename, collision fix and both checks are all written out in the servlet.**
   - **Cost:** `Recipe` cannot enforce the order. The collision fix has to run after the user renames and before the checks, and the order matters. Any future caller (CLI/batch apply, an extension, tests) would have to copy all four steps in that order. Today the order can only be tested through HTTP.
   - **More general change:** add one method, `Recipe.prepareForProject(Set<String> projectColumns, Map<String,String> renames)`. It applies the renames, avoids collisions, checks for missing and existing columns, and throws. The command then becomes a single call.

2. **`ApplyOperationsCommand.java:105`: the `if (!recipe.getInternalColumns().isEmpty())` guard repeats a case `avoidInternalColumnCollisions` already handles.**
   - **Cost:** one more branch to keep in step, and the method is less self-contained.
   - **More general change:** call the method unconditionally, and have it return `this` when nothing needs renaming.

3. **`ApplyOperationsCommand.java:106`: the caller has to collect `columnModel.getColumnNames()` into a set itself.**
   - **Cost:** a stream/collect step that each caller repeats. With item 1 this becomes one parameter.

4. **`Recipe.java:203-212`: a hand-written dedup loop that names columns `name_2`, `name_3`, …**
   - **Cost:** `ColumnModel.getUnduplicatedColumnName` (`ColumnModel.java:149`) uses a different scheme (`name2`), so users see two styles.
   - **More general change:** you can't reuse it as-is, because it only checks the project's columns, not the recipe's new and internal ones. Instead, pull out a small static helper `uniqueName(String base, Set<String> taken)` and have both use it.

5. **`Recipe.java:28-31`: three nullable cached sets, each filled lazily by its own null check.**
   - **Cost:** a small risk of the caches getting out of step.
   - **This one is fine as written.** Keeping the cached results in one object would be tidier, but that is outside the scope of this diff.
