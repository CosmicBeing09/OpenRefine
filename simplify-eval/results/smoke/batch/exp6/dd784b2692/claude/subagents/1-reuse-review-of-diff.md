# Reuse review of diff

I found no reuse problems in this change, with one caveat: Bash was denied, so I couldn't run `git diff`, grep or `unzip`/`javap`. I reviewed the post-change file directly (`/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp6/worktrees/dd784b2692-032711/main/src/com/google/refine/exporters/CsvExporter.java`). The univocity point below comes from what I know of the library, not from inspecting the jar.

1. **`CsvExporter.java:172-231`, `DoubleBackslashFilterWriter`.** I know of no existing setting or helper that replaces it.
   - **univocity:** `TsvWriterSettings`/`TsvFormat` (2.9.x) only expose `setEscapeChar` and `setEscapedTabChar`, plus line joining. None of these turns off backslash escaping. Changing the escape char isn't a substitute, because tabs and newlines would then be escaped with the new char. The class Javadoc at lines 168-171 says the same.
   - **Commons IO / Lang / Text:** no streaming writer that replaces a char sequence. Commons IO has `ProxyWriter`/`FilterWriter`-style bases but no replacing writer. Commons Text has no streaming `StringEscapeUtils` unescape for `\\` alone.
   - **Small overlap:** the class could extend Commons IO `ProxyWriter` instead of `java.io.FilterWriter`, but that saves nothing.
   - **Cost:** none. Keeping it is justified.

2. **`CsvExporter.java:113-114`, line-separator escape-char check.** It already reads the escape char from the univocity format (`tsvSettings.getFormat().getEscapeChar()`). No `ParsingUtilities` or univocity validator does this check. The only nit is that the message hardcodes `(\\)` instead of using the value it just looked up, which is a small consistency cost, not a reuse problem.

3. **Line 95 (logging instead of `printStackTrace`) and line 146 (flush in `endFile`).** Both already use the existing SLF4J logger and the univocity `AbstractWriter.flush()`. Nothing is re-implemented.

I couldn't check whether other exporters, importers or `ParsingUtilities` already have TSV backslash-unescape logic, or confirm the univocity version in `~/.m2`. If Bash is enabled, `javap -cp <univocity jar> com.univocity.parsers.tsv.TsvFormat com.univocity.parsers.tsv.TsvWriterSettings` would settle the univocity point.
