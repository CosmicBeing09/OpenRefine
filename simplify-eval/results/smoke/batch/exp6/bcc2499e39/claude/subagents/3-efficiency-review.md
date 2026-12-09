# Efficiency review

I found no efficiency regressions in this diff. The hot path costs the same per row as before, and the costs you suggested checking were already in the code before this change.

**Introduced or materially touched:**
- **`ScatterplotFacet.java:640-650`, `scale()` helper:** it does the same work as the old inline code, two subtractions, one divide and up to two `log10` calls per axis. The extra static call is trivially inlined by the JIT. No added cost.
- **Enum `==` checks** in `createRotationMatrix`, `translateCoordinates` and `getRotation`: just as cheap as the old int comparisons. No cost.
- **`ScatterplotFacet.java:710-717`, `from_x_pixels` etc.:** these fields now read `config.size` (an int widened to double) instead of `config.l`. They are still computed once per filter, not once per row. No cost.
- **`GetScatterplotCommand`:** the try-with-resources change and the switch from getter/setter shims to direct enum fields are neutral or slightly cheaper (no `toString()`/`toLowerCase()` string parsing at deserialization).

**Already there before this diff (worth fixing while the code is open):**
1. **`ScatterplotFacet.java` `scale()`, called per row from `translateCoordinates`:** in LOG mode, `Math.log10(range + 1)` is recomputed on every row even though `min`/`max` don't change. That is one wasted `log10` per axis per row, roughly 20-40 ns each, so noticeable on projects with millions of rows. Fix: compute `size / log10(range+1)` (or `size / range` for LIN) once per axis when the filter or visitor is built, then do one multiply per row.
2. **`ScatterplotFacet.java:721`, `checkValues`:** allocates a `new Point2D.Double` per row. Escape analysis probably removes it once the code is hot, but that isn't guaranteed through the `AffineTransform.transform` call. Fix: reuse one per-filter instance (filters run sequentially) or work on plain doubles.
3. **The anonymous `DualExpressionsNumberComparisonRowFilter`:** it holds a reference to the whole enclosing `ScatterplotFacet` (config, evaluators, error strings). This matters little because the filter's lifetime is tied to the facet anyway.
