# Reuse review

I found three reuse problems. The four operation call sites are fine; the problems are where the helper lives and some overlapping logic.

1. **`main/src/com/google/refine/operations/ExpressionRenamingUtils.java:44`**: the helper repeats a parse, rename and `getFullSource()` routine that already exists, and it is in the wrong module to replace the existing copies.
   - That routine already appears four times in `modules/core`, in the `renameColumnDependencies` methods of `ListFacet` (~l.160), `RangeFacet` (~l.156), `TimeRangeFacet` (~l.133) and `ScatterplotFacet` (~l.208, twice).
   - Because the new helper is in `main`, which `modules/core` cannot depend on, the facets can't call it. There are now five versions of the same logic, and the "only rewrite when a non-base, non-identity rename applies" rule covers the operation expressions but not the facet expressions.
   - Each of these operations also calls `getEngineConfig().renameColumnDependencies(...)`, so in one rename the operation's expression is protected and its facets' expressions are not.
   - Fix: move the helper into `modules/core`, e.g. `com.google.refine.expr`, and have the four facets' `renameColumnDependencies` call it too.

2. **`ExpressionRenamingUtils.java:73` (`isNonIdentityRename`) and `ApplyOperationsCommand.java:96-99`**: identity renames are filtered out twice. The command already removes old-name → same-name entries before calling `recipe.renameColumns`, and the helper then checks for them again. The cost is two places to keep in sync and some doubt about which one is the real guard. Keep only one: the helper check if other callers of `renameColumns` are expected, otherwise the command filter.

3. **`ExpressionRenamingUtils.java:49,63`**: the helper parses the expression and computes its column dependencies itself. Each calling operation already does that work in `getColumnDependenciesWithoutEngine()`, for example `MassEditOperation.java:127`, `TextTransformOperation.java:114`, `ColumnAdditionOperation.java:105` and `ColumnAdditionByFetchingURLsOperation.java:157`. The cost is one extra parse per rename and dependency logic written in two places. Passing in the already-parsed `Evaluable` would remove the repeat; this one is small.

The operations that only rename their engine config, and the wikibase extension's `PerformWikibaseEditsOperation`, don't use expressions this way, so they're unaffected.
