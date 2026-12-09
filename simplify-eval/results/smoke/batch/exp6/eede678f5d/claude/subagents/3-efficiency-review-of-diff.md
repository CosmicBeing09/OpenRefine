# Efficiency review of diff

**None.** I found no efficiency problems in this diff.

- **Lines 95-97 in `WbQuantityExpr.java`:** the guard is just a `scale()` lookup and two int comparisons. It allocates nothing and captures nothing, and the cost is tiny next to the `new BigDecimal(originalAmount)` parse right before it. Writing it as `Math.abs(scale) > 1000` would be shorter but no faster. (`Math.abs(Integer.MIN_VALUE)` stays negative, so that form would let a scale of `Integer.MIN_VALUE` through.)
- **Line 96:** `new NumberFormatException()` builds a stack trace each time it is thrown. That only happens for rows with extreme exponents, and those rows already end in a thrown exception (`SkipSchemaExpressionException`), so the normal path costs nothing extra.

If anything, the guard saves work: it stops runaway `toPlainString()` calls on lines 103, 104 and 107 that could otherwise allocate gigabytes.

One small cost on line 102 was there before this change, so it's outside this diff. `new BigDecimal("0.5")` parses the string again on every row that uses E-notation. A `private static final BigDecimal HALF` constant, or `BigDecimal.valueOf(5, 1)`, would avoid that.
