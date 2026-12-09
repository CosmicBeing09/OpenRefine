# Reuse review

I found no existing helper that the new code should be calling. One small simplification is worth making. Details:

1. **`modules/core/src/main/java/com/google/refine/operations/Recipe.java:203-213`**: the hand-rolled "append `_N` until unique" loop has no helper it could switch to.
   - **Closest match:** `com/google/refine/model/ColumnModel.java:150`, `synchronized public String getUnduplicatedColumnName(String baseName)`. It only checks the live `_nameToColumn` map of one project. The recipe needs to check against project columns plus `getNewColumns()` plus `getInternalColumns()`, and `Recipe` has no `ColumnModel` to call it on. It also produces `foo2`, not `foo_2`.
   - **Other candidates:** `ImporterUtilities.setupColumns` (line 168) and `getOrAllocateColumn` (line 131) contain their own inline dedup loops that also work on project state. Neither is callable here.
   - **Cost of leaving it:** this is now the third or fourth separate "make a name unique" loop, each with a different suffix style (`foo2`, `foo 2`, `foo_2`). An optional cleanup is to pull out a static `String uniquify(String base, Set<String> taken)` helper (for example in `ColumnModel` or a util class) and have `getUnduplicatedColumnName` delegate to it. This diff doesn't require that.

2. **`main/src/com/google/refine/commands/history/ApplyOperationsCommand.java:106`**: `project.columnModel.getColumnNames().stream().collect(Collectors.toSet())` has no existing set-returning helper. `getColumnNames()` returns a `List<String>`.
   - **Fix:** use `new HashSet<>(project.columnModel.getColumnNames())`. It is shorter and lets you drop the new `Collectors` import. This is minor.

3. **`modules/core/src/test/java/com/google/refine/operations/RecipeTests.java`**: the test stubs `ColumnRenameOperation` and `ColumnRemovalOperation` copy the real classes in `main/src/com/google/refine/operations/column/`. That is justified, because `modules/core` can't see `main`, as the existing Javadoc on the stubs says. The `renameColumns`, `equals` and `hashCode` added to the stub are needed for the new test, so there's nothing to reuse.

4. **`ApplyOperationsCommand.java:118-125`**: the new "new columns must not exist" loop copies the shape of the "required columns" loop just above it. It's two short inline loops, so this is a minor duplicated pattern rather than a missed helper.
