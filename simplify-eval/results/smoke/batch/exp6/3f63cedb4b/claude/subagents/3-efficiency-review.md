# Efficiency review

I found no efficiency problems worth fixing. The diff adds no repeated parsing and nothing on a hot path: `renameColumns()` runs once per operation per apply-operations request, on small expression ASTs.

1. **`ExpressionRenamingUtils.java`, lines ~49–67: the expression is walked twice when a rename is needed.**
   - `getColumnDependencies()` walks the AST and builds a `Set`, then `renameColumnDependencies()` walks it again, rebuilds it, and `getFullSource()` turns it back into text.
   - **Cost:** one extra tree walk and one set per operation, which is microseconds.
   - **Cheaper option:** none that keeps the behaviour. The pre-check is what lets an unchanged expression keep its original text, including escaped backslashes. Leave it.

2. **`ExpressionRenamingUtils.java`, line ~52, plus all four `renameColumns()` methods (e.g. `MassEditOperation.java` ~168–179): the "nothing changed" result is thrown away.**
   - When no rename is needed, the helper returns `Optional.of(expression)`. Callers still build a new operation and call `engineConfig.renameColumnDependencies()`, which copies the facets.
   - **Cost:** one object and one engine-config copy per untouched operation. The old code did the same, so this is a missed saving, not a new cost.
   - **Cheaper option:** have the helper say whether anything changed. Callers can then `return this` when the expression and every column name they hold (base, new, and those referenced by facets) are unchanged.

3. **`ApplyOperationsCommand.java`, lines 96–99: the parsed renames map is copied by a stream.**
   - **Cost:** one extra small map per request, which is negligible. It is also a net win: when every rename is an identity rename, the existing `!renames.isEmpty()` check now skips `recipe.renameColumns()` entirely.
   - **Cheaper option:** `renames.entrySet().removeIf(e -> e.getKey().equals(e.getValue()))` filters the map Jackson already produced in place, with no copy. It also keeps the request's ordering, which `Collectors.toMap` (a `HashMap`) does not.

4. **No long-lived captures.** The helper is a stateless static class, and no lambdas or `Optional`s outlive the call.

Overall verdict: none of these needs a change for performance. Only item 2 is a small design improvement worth considering.
