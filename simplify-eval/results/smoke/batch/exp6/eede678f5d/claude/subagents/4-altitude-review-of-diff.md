# Altitude review of diff

Mostly none: the guard is at the right depth. There are two small points about the threshold, neither a blocker.

**Is it the root cause, and are there other call sites?**
- `WbQuantityExpr.evaluate` (`/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp6/worktrees/eede678f5d-033034/extensions/wikibase/src/org/openrefine/wikibase/schema/WbQuantityExpr.java`) is the only place in the repo, outside tests, that calls `new BigDecimal`, `toPlainString()` or `scaleByPowerOfTen`. That covers `extensions/wikibase/src` and `main/src`.
- Everything else only reads `QuantityValue`s after the guard has run: `QSValuePrinter`, `QuantityScrutinizer`, `DifferenceWithinRangeScrutinizer`, `LaxValueMatcher` and `PointerExtractor`. Of these, only `QSValuePrinter` builds strings, and it uses `toString()`, which stays compact. None of them expands an extreme exponent.
- So there is one entry point for amounts users type in, and this is it. A shared parsing helper would wrap a single caller, so I wouldn't add one now. Values fetched from Wikibase don't go through here, but Wikibase already limits their size.
- The check is the right test: the length of the plain string is about precision + |scale|, and precision is limited by the input length. Checking the scale therefore limits every `toPlainString()` and `scaleByPowerOfTen` call below it, including the uncertainty bounds.

**Threshold (1000): placement and naming**
1. **Line 95, unnamed magic number.** Cost: `1000` is written twice inline and nothing explains where it comes from. Change: make it a named `private static final int MAX_ABS_SCALE` (or similar) with a comment saying why.
2. **Line 95, limit doesn't match what Wikibase accepts.** Cost: amounts with up to about 1000 digits pass this check, yet Wikibase will probably reject them when they are uploaded. I recall that Wikibase's `DecimalValue` caps the serialized amount at 127 characters, but I haven't checked that here. If so, the user gets a late upload error rather than the early `ignored-amount` QA warning. Change: if the cap is confirmed, test the real constraint after expansion, e.g. `toPlainString().length() <= 127`. Keep the scale check as the cheap guard against memory blow-up that runs before expanding. That turns an arbitrary number into the platform's own rule.
