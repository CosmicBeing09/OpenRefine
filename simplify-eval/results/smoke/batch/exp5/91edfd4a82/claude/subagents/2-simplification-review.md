# Simplification review

Simplification findings, most valuable first:

1. **ApplyOperationsCommand.java:105**: The `getInternalColumns().isEmpty()` guard is in the wrong place. It skips the call only when the recipe has no internal columns at all. When internal columns exist but none of them clash, `renameColumns(emptyMap)` still rebuilds every operation into a new `Recipe`, and that throws away the cached analysis, so `getRequiredColumns()` runs the whole `validate()` again. **Simpler:** put `if (rename.isEmpty()) return this;` inside `avoidInternalColumnCollisions` and call it unconditionally with no guard.

2. **ApplyOperationsCommand.java:106**: `getColumnNames().stream().collect(Collectors.toSet())` needs an extra import, and the method copies the set straight away anyway (`new HashSet<>(projectColumnNames)`). **Simpler:** change the parameter to `Collection<String>`, pass `project.columnModel.getColumnNames()` directly, and drop the `Collectors` import. Otherwise use `new HashSet<>(...)`.

3. **Recipe.java:206-211**: The do/while starts the counter at 1 and increments it before the first use, so the first number tried is really 2, which hides the intent. **Simpler:** `int n = 2; while (allColumns.contains(conflicting + "_" + n)) n++;`. This also replaces `String.format` with plain concatenation.

4. **Recipe.java:120-123**: Four lines with a temporary set (copy, `retainAll`, `addAll`, `removeAll`) just to move deleted columns from `newColumns` to `internalColumns`. **Simpler:** `for (String c : diff.getDeletedColumns()) if (newColumns.remove(c)) internalColumns.add(c);`

5. **Recipe.java:200-201**: Copying the set and calling `retainAll` to get the clashing names only feeds the loop below. **Simpler:** loop over `getInternalColumns()` directly and skip names where `!allColumns.contains(name)`.

6. **ApplyOperationsCommand.java:110-125**: The new "column must not exist" loop copies the "required column" loop with the condition flipped. The local `newColumns` is used only once. **Simpler:** inline `recipe.getNewColumns()` in the loop, or write a small helper `checkColumns(set, mustExist, msg)`.

7. **Recipe.java:165-170**: This is a third copy of the lazy getter pattern (`if (field == null) validate(); return field;`) over three fields that are always computed together. **Simpler:** one private `ensureAnalyzed()` method, or a single field holding all three results.

No files were edited.
