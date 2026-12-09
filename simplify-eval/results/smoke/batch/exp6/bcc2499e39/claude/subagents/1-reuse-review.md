# Reuse review

I found four reuse issues. None of them stops the change from working, but the diff touches every field involved, so they are cheap to fix now. No other callers of the removed APIs (`getAxisDim`, `ScatterplotFacetConfig.getRotation(String)`, the int `LIN`/`LOG`/rotation constants) are left anywhere; everything that remains already uses the new enums.

1. **`main/src/com/google/refine/commands/browsing/GetScatterplotCommand.java:98-123`** — `PlotterConfig` repeats most of `ScatterplotFacet.ScatterplotFacetConfig` (`ScatterplotFacet.java:~118-170`): size, dot, dim_x, dim_y, rotation, color, cx/ex/cy/ey, with the same JSON keys.
   - **Cost:** two copies of the parsing rules, and their defaults already differ (dot 100 vs 0.5; color is ignored in the facet config). `PlotterConfig` could extend `ScatterplotFacetConfig` and add only `base_color`.

2. **`GetScatterplotCommand.java:142-189`** — `draw()` re-implements `ScatterplotFacet.initializeFromConfig` (`ScatterplotFacet.java:425-471`): column lookup, `MetaParser.parse`, `getBinIndex`, min/max.
   - **Cost:** about 45 duplicated lines. `draw()` also looks up each column twice, and the two copies handle parse errors differently. Building a `ScatterplotFacet` from the config and reusing its index and min/max values would remove this.

3. **`modules/core/src/main/java/com/google/refine/browsing/facets/ScatterplotFacet.java:358-362`** — the facet's `getRotation()` copies the new `ScatterplotFacetConfig.getRotation()` (lines 140-145), including the `NO_ROTATION ? null` check.
   - **Cost:** the "don't serialize the default" rule lives in two places. It should just return `config.getRotation()`.

4. **`ScatterplotFacet.java:519-521` and `549-551`** — both `computeChoices` overloads build `ScatterplotDrawingRowVisitor` with the same 12-argument call, and the command repeats it at `GetScatterplotCommand.java:192-194`.
   - **Cost:** the constructor signature this diff changed has to be edited in three places. A constructor or factory that takes the config and the min/max values would cover all three calls (which is easier once item 1 is done).

**Minor:** `ScatterplotDrawingRowVisitor.java:73-75` — the constructor line widened by this diff is over the 120-character limit, so `./refine lint` will reformat it.
