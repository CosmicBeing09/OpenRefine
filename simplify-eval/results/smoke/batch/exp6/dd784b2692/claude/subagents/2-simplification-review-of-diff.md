# Simplification review of diff

I found six simplification issues in the diff. All are minor, and none changes behaviour if fixed.

**`main/src/com/google/refine/exporters/CsvExporter.java`**

1. **Lines 186–197: copy-pasted loops.** `write(char[], off, len)` and `write(String, off, len)` repeat the same loop, differing only in `cbuf[i]` vs `str.charAt(i)`.
   - Simpler: have the String overload reuse the char path, e.g. `write(str.toCharArray(), off, len)` (copies the whole string), or `str.getChars(off, off + len, buf, 0)` into a buffer, then call the char[] overload.
   - Cost: two copies of the loop that must stay in sync.

2. **Lines 211–222 vs 225–229: duplicated write-and-reset.** In `writeChar`, the branch for a second backslash is `out.write('\\'); pendingBackslash = false;`, which is exactly what `flushPendingBackslash()` already does.
   - Simpler: `if (c == '\\') { if (pendingBackslash) flushPendingBackslash(); else pendingBackslash = true; } else { flushPendingBackslash(); out.write(c); }`.
   - Even simpler: toggle the flag, i.e. `pendingBackslash = !pendingBackslash; if (!pendingBackslash) out.write('\\');`.
   - Cost: the "emit a backslash and clear the flag" logic lives in two places.

3. **Line 94: stale comment.** `// Ignore and keep options null.` is wrong twice over. `options` was already set to `new Configuration()` at line 89, so it is never null. And the exception is now logged, not ignored.
   - Simpler: delete the comment; the log message already says "ignored".
   - Cost: it misleads readers about whether `options` can be null.

4. **Lines 113–115: awkward escape-char check.** `lineSeparator.contains(String.valueOf(tsvSettings.getFormat().getEscapeChar()))` reads the escape char from the settings, but the error message hardcodes `\\` anyway.
   - Simpler: `lineSeparator.indexOf('\\') >= 0`, or keep the lookup and put that char into the message.
   - Cost: an extra String allocation and indirection, and the check and the message can drift apart.

5. **Lines 60–61: leftover field.** After the diff removed `TSV_FORMAT` and `DEFAULT_SEPARATOR`, `DEFAULT_FORMAT` is only used once, to derive `DEFAULT_LINE_ENDING`.
   - Simpler: `static String DEFAULT_LINE_ENDING = new CsvWriterSettings().getFormat().getLineSeparatorString();`
   - Cost: one static field that adds nothing (low priority).

**`main/tests/server/src/com/google/refine/exporters/TsvExporterTests.java`**

6. **Lines 164–168, `exportTsvWithBackslashLineSeparator`: unused setup.** The `IOException` is thrown inside `export()` before any project rows are read. So the `testCell` local, the `cells.set(...)` call, and probably `CreateGrid(3, 3)` don't affect the outcome.
   - Simpler: keep only the `when(options.getProperty("options"))` stub and the `assertThrows`.
   - Cost: the setup suggests the cell content matters to the test, which hides what is actually being tested.

The deletion of the commented-out dead test in `CsvExporterTests.java` is a good cleanup, with nothing to flag.
