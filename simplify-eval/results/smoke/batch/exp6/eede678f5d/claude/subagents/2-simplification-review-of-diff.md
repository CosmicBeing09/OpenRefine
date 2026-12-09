# Simplification review of diff

Two findings, both minor. The added check is otherwise about as simple as it can be.

1. **`extensions/wikibase/src/org/openrefine/wikibase/schema/WbQuantityExpr.java:95`**: `1000` is a magic number and it appears twice (`scale() > 1000 || scale() < -1000`).
   - **Simpler form:** a named constant, e.g. `private static final int MAX_ABS_SCALE = 1000;`, used as `scale > MAX_ABS_SCALE || scale < -MAX_ABS_SCALE`.
   - **Cost:** readers can't tell why the limit is 1000, and the two copies can drift apart.
   - **Caveat:** don't shorten it to `Math.abs(scale) > MAX`. `Math.abs(Integer.MIN_VALUE)` is still negative, so a scale of `Integer.MIN_VALUE` (which an input like `"1E+2147483648"` can produce) would pass the check.

2. **`WbQuantityExpr.java:96`**: `throw new NumberFormatException()` uses an exception to jump to the catch block's warning-and-skip code.
   - **Direct alternative:** move that code (lines 109-114) into a small helper such as `skipInvalidAmount(ctxt, originalAmount)` and call it from both places.
   - **Cost of the current form:** a fake exception with no message, and the catch now handles two different failure causes.
   - **Verdict:** acceptable as is. The throw reuses the existing path in one line, and the helper only pays off if more checks like this get added.

Nothing to flag in the three new tests in `WbQuantityExprTest.java` (lines 116-132).
