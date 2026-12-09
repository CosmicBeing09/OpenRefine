The code was already clean apart from one small cleanup, which I've applied. I haven't run the tests: the Maven command needed your approval, which wasn't given.

**Fixed (in `WbQuantityExpr.java`):**
- **Magic number:** `1000` was written twice inline. It's now a named constant `MAX_ABS_SCALE` with a comment explaining why it exists, and `scale()` is read once into a local. I kept the two-sided comparison on purpose: `Math.abs(Integer.MIN_VALUE)` stays negative, so writing it as `Math.abs(scale) > MAX` would let an input like `"1E+2147483648"` through. Behavior is unchanged.

**Skipped:**
- **Throwing `NumberFormatException` to reach the catch block:** the reviewer judged it acceptable. Pulling the warning-and-skip code into a helper only pays off if more checks like this get added.
- **Using Wikibase's own size limit instead of 1000:** the altitude reviewer thinks Wikibase rejects amounts longer than about 127 characters, but couldn't confirm it. If that's right, amounts that pass this guard could still fail later at upload. Checking that would change intended behavior and needs the limit confirmed first, so I left it out.
- **Reparsing `new BigDecimal("0.5")` on every row (line 102):** this was there before the change and is outside the diff.

**No changes needed:**
- **Reuse:** nothing in the codebase already does this check.
- **Efficiency:** the guard costs almost nothing.
- **Altitude:** this is the only place user-typed amounts are parsed and expanded, so the guard is at the right depth.

To check the edit, run: `mvn -pl extensions/wikibase -am test -Dtest=WbQuantityExprTest -Dsurefire.failIfNoSpecifiedTests=false`, then `./refine lint`. The change is uncommitted.
