# Simplification review

I found 10 places where the diff adds or keeps unneeded complexity. None of the simpler forms below changes the JSON wire format.

**`modules/core/src/main/java/com/google/refine/browsing/facets/ScatterplotFacet.java`**

1. **L81:** `@JsonInclude(Include.ALWAYS)` on the `LIN` enum constant does nothing, because `@JsonInclude` has no effect on an enum constant. It only adds noise and suggests to readers that it matters. Drop it.
2. **L81, L87:** `@JsonEnumDefaultValue` is inert. `ParsingUtilities.mapper` (L86-103) never turns on `READ_UNKNOWN_ENUM_VALUES_USING_DEFAULT_VALUE`, so an unknown value like `"right"` still throws. The annotations and the new import look like a fallback that doesn't exist. Either drop them or enable the feature on purpose.
3. **L140-145 and L358-362:** the rule "NO_ROTATION means null" is written twice. The facet getter should just be `return config.getRotation();`, keeping one copy of the rule.
4. **L137/140/348/358:** the diff mixes `@JsonProperty(value = X)` with `@JsonProperty(X)` everywhere else, and even within one pair (L343 vs L348). Use `@JsonProperty(X)` throughout.
5. **L640-650, the new `scale()`:** it reassigns its own parameter `value` and then returns it. Simpler: `return dim == LinLog.LOG ? Math.log10(relative + 1) * size / Math.log10(range + 1) : relative * size / range;`. Even simpler, make it a method on `LinLog` so the `if` goes away.
6. **L150-157, L248:** the diff marks `getColor()` as dead with a comment but leaves it in, and `color_str` is still copied in `renameColumnDependencies`. Delete `getColor()` instead of commenting it. `color_str` has to stay, because `getColorString` still writes `"color"` to the JSON.
7. **L93-115, L131-166:** the example-JSON comment has misaligned `*` and `@formatter` markers. Comments like "Default value 0 if missing" repeat the code next to them, and `= 0` is already Java's default for a double. Drop the explicit `= 0` and the comments that repeat the initializers.

**`ScatterplotDrawingRowVisitor.java` L57-58, L75; `GetScatterplotCommand.java` L105-109**

8. Writing `ScatterplotFacet.LinLog` and `ScatterplotFacet.Rotation` out in full pushes L75 past the 120-character limit. Import the nested types instead. The visitor also keeps `double l` as a copy of `size` (L60, L87); this predates the diff, but the diff touches the code right next to it.

**`GetScatterplotCommand.java` L111**

9. The new TODO about `color_str` is a placeholder question in the code, not a change. Remove it or open an issue for it.

**`main/tests/server/.../ScatterplotFacetTests.java` L296-367**

10. There are four near-identical JSON blobs, and the diff adds the fourth (`configJsonLog`). They differ only in 1-3 fields. Use one template with `.formatted(dim, r, ex, ey, cy)`, which cuts about 55 lines and makes the differences visible.

**`main/tests/cypress/.../scatterplot-facet.cy.js` L180-206**

11. The three helper calls repeat the same `from_x/to_x/from_y/to_y` arguments. Move the selection into the helper's base config and pass only `{dim_x, dim_y, r}`. The two-level `then` nesting (url, then CSRF token) could also move into the helper, leaving the test body flat.
