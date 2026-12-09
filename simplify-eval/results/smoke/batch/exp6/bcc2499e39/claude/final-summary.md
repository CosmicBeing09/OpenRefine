I made six cleanups across four files. None has been compiled or tested: the request to run Maven formatting/build needed permission, so I couldn't run it. Before committing, run `./refine lint` (CI fails without it) and the `ScatterplotFacetTests` / `ScatterplotDrawCommandTests` test classes. The changes are uncommitted.

**Fixed:**
1. **Duplicate "omit default rotation" rule** (`ScatterplotFacet.java`): `ScatterplotFacet.getRotation()` now returns `config.getRotation()`, so the rule that `NO_ROTATION` isn't written to JSON lives in one place instead of two.
2. **`scale()` helper** (`ScatterplotFacet.java`): it reassigned its own parameter in an if/else; it's now a single conditional return.
3. **Inconsistent annotations** (`ScatterplotFacet.java`): `@JsonProperty(value = X)` is now `@JsonProperty(X)`, matching the rest of the file.
4. **Annotation that did nothing** (`ScatterplotFacet.java`): removed `@JsonInclude(Include.ALWAYS)` from the `LIN` enum constant; it has no effect on an enum constant.
5. **Long qualified names** (`ScatterplotDrawingRowVisitor.java`, `GetScatterplotCommand.java`): imported the nested `LinLog` and `Rotation` types instead of writing `ScatterplotFacet.LinLog` etc. This also brings the visitor's constructor signature, which was over 120 characters, back under the limit.
6. **Repeated test arguments** (`scatterplot-facet.cy.js`): the same `from_x`/`to_x`/`from_y`/`to_y` selection was passed in all three helper calls. It's now in the helper's base config, so each call passes only `dim_x`, `dim_y` and `r`.

**Skipped:**
- **`PlotterConfig` copies `ScatterplotFacetConfig`, and `draw()` copies `initializeFromConfig`:** this was flagged by both the reuse and altitude reviews. Merging them is a larger refactor outside this diff, and the two classes have different defaults (`dot` is 100 in one and 0.5 in the other), so it would change behaviour.
- **`@JsonEnumDefaultValue` does nothing:** it only works if the shared JSON mapper enables reading unknown enum values as the default, and it doesn't. That means unknown values such as the old `"right"`/`"left"` rotations now throw an error, where before they fell back to no rotation. Fixing that is a behaviour decision, so it belongs in `/code-review` rather than this cleanup.
- **Dead `getColor()`:** a false positive; it's still called in two places in `ScatterplotFacet`.
- **Dropping the facet's `dim_x`/`dim_y`/`r` getters, and replacing the null-returning getter with field-level `@JsonInclude(NON_DEFAULT)`:** both would change the JSON output.
- **Turning the four near-identical test JSON blocks into one template:** a small gain that would make the tests harder to read.
- **The new TODO in `GetScatterplotCommand.java`, and the "Default value … if missing" comments:** left as they are, since they record the author's intent.
- **Efficiency:** the diff adds no new cost. Two older issues remain in the per-row path: `log10(range+1)` is recomputed for every row, and a `Point2D` is allocated in each `checkValues` call. They predate this diff, so I left them.
