# Simplification review

I found six simplification issues. I checked every leftover import: none are unused. `Evaluable`, `MetaParser` and `ParsingException` are still used in all four operation files by `validate()`, `getColumnDependenciesWithoutEngine()` and the row visitor. `NotImplementedException` was correctly dropped from `MassEditOperation`, and `Collectors` in `ApplyOperationsCommand` was already imported and used at line 110.

1. **`ExpressionRenamingUtils.java:46,63,72`**: The `Optional<String> baseColumnName` parameter always gets a value. All four callers pass `Optional.of(...)`, so the `isPresent()` check in `isBaseColumn` never takes its false branch. **Simpler:** take a plain `String baseColumnName` and wrap it once for `getColumnDependencies`. **Cost:** four needless wrappings and one dead branch.

2. **`ExpressionRenamingUtils.java:60-76`**: Three private helpers (`requiresExpressionRename`, `isBaseColumn`, `isNonIdentityRename`) wrap what is really one condition. **Simpler:** `deps.isPresent() && deps.get().stream().anyMatch(c -> !c.equals(base) && !c.equals(newColumnNames.getOrDefault(c, c)))` inline. **Cost:** about 17 lines and three method hops for one predicate.

3. **`ApplyOperationsCommand.java:96-99` vs `ExpressionRenamingUtils.java:72-75`**: Identity renames are filtered twice. The command strips them, and the util checks `!newName.equals(columnName)` again. **Simpler:** keep the check in one place. The util is the general one, so the command's filter only adds value as an early `isEmpty()` skip. **Cost:** two places to keep in sync.

4. **Four `renameColumns()` bodies** (`MassEditOperation:168-179`, `TextTransformOperation:149-162`, `ColumnAdditionOperation:165-178`, `ColumnAdditionByFetchingURLsOperation:234-250`): Each repeats the same call, `isEmpty` check and `.get()`. **Simpler:** `return ExpressionRenamingUtils.renameExpressionIfNeeded(...).map(expr -> new Op(...)).orElse(this);`. **Cost:** about 4 boilerplate lines in each of the 4 operations.

5. **`ExpressionRenamingUtils.java:44`**: The name and return type mix two meanings. An empty result means "parse failed", while "no rename needed" returns the original string. Callers can't tell these apart, and they build a new operation either way. **Cost:** the name "IfNeeded" suggests a skip that callers never use.

6. **`ExpressionRenamingUtils.java:49`**: It parses the expression again, although each operation already parses it the same way in `getColumnDependenciesWithoutEngine()`. **Cost:** a small duplicated parse-and-dependency path. Accepting a parsed `Evaluable` would remove it.
