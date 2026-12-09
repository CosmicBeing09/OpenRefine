# Reuse review of diff

No reuse issues found in this diff.

What I searched:
- **The wikibase extension (`extensions/wikibase/src/org/openrefine/wikibase/`):** the new check in `WbQuantityExpr.java` (lines 95-97) is the only place that limits `BigDecimal.scale()`. The only other `scale()` use is in `qa/scrutinizers/QuantityScrutinizer.java:81`, and it does something different (it checks `scale() > 0` for integer-valued constraints). `QSValuePrinter` and `LaxValueMatcher` only read quantity bounds; neither parses or validates amounts.
- **`modules/core` and `main`:** there is no helper that parses or limits `BigDecimal` values. The only hit, `JsonValueConverter.java`, just checks JSON number types.
- **Constants:** nothing like `MAX_SCALE` or `MAX_EXPONENT` exists anywhere in the repo, so the literal `1000` doesn't duplicate an existing constant.
