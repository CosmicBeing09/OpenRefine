# Altitude review

I found four altitude issues. The diff fixes the root cause (the `@JsonIgnore`'d enum fields) at the right level, but it leaves two copies of the config schema and some special-casing that only patches symptoms.

1. **`GetScatterplotCommand.java:100-121` (`PlotterConfig`)**: this class declares the same JSON schema as `ScatterplotFacetConfig` again (`l`, `dot`, `dim_x`, `dim_y`, `r`, `cx`, `cy`, `ex`, `ey`). The two copies have different defaults, e.g. `dot` is 100 in one and 0.5 in the other.
   - **Cost:** #4926 happened because the two copies drifted apart, and this diff had to fix the same fields in both places.
   - **More general change:** make `PlotterConfig extends ScatterplotFacetConfig` (or embed it) and add only `color`/`base_color`. `draw()` repeats the column, expression and bin-index setup from `initializeFromConfig`, so that could be shared too.

2. **`ScatterplotFacet.java` ~140-145 (config) and ~358-362 (facet)**: the "NO_ROTATION becomes null" rule is written twice, once in each getter, and each getter's field also carries a `@JsonProperty`.
   - **Cost:** the same rule lives in two places, plus a confusing field/getter pair.
   - **More general change:** put `@JsonInclude(Include.NON_DEFAULT)` on the `rotation` field and drop both getters, or just always emit `"r":"none"`. The frontend accepts "none" (`scatterplot-facet.js:122,178-182`). The omission seems to exist only to keep the old test JSON unchanged.

3. **`ScatterplotFacet.java` ~343-362 (`getDimX`, `getDimY`, `getRotation` on the facet)**: the facet's own JSON echoes config fields, but the frontend's `updateState` (`scatterplot-facet.js:300-339`) only reads `from_*`, `to_*` and `error`.
   - **Cost:** dead API surface that each config fix has to keep in sync.
   - **More general change:** drop these getters, or serialize the config through one `@JsonUnwrapped` property.

4. **`ScatterplotFacet.java:81-88` (enum annotations)**: `@JsonEnumDefaultValue` does nothing, because `ParsingUtilities.mapper` doesn't enable `READ_UNKNOWN_ENUM_VALUES_USING_DEFAULT_VALUE`. `@JsonInclude(ALWAYS)` on an enum constant also has no effect.
   - **Cost:** the annotations suggest the code tolerates unknown values like the legacy "right"/"left" when it doesn't.
   - **More general change:** enable the feature on the mapper, or use `@JsonCreator` on the enum, which also restores the legacy aliases.

On the frontend: `scatterplot-facet.js` and `scatterplot-dialog.js:131-133,183-185` send `dim_x`/`dim_y` as "lin"/"log" and `r` as "none"/"cw"/"ccw", which matches the new enums. The export URL sends `l: 500` (`scatterplot-facet.js:266`), which goes to `PlotterConfig.size`.
