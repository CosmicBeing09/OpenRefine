I applied the cleanups from the four reviewers, but none of it has been compiled or tested. Maven needed permission I didn't have, so `TsvExporterTests`/`CsvExporterTests` and `./refine lint` still need running. The changes are uncommitted in the working tree.

**What I changed**
- **Speed (`CsvExporter.java`, `DoubleBackslashFilterWriter`):** the filter was writing every character of the export with a separate unbuffered write call, even when the data had no backslashes. It now passes each run of ordinary characters through in one call and only does extra work at backslashes. The output should be the same as before.
- **Duplicated code in the filter:** the two copy-pasted loops for strings and character arrays now share one routine, and the separate `writeChar` method is gone.
- **Line-separator check:** it now uses `indexOf(escapeChar)` instead of creating a one-character string, and the error message shows the escape character it actually checked rather than a hard-coded `\`.
- **Stale comment:** removed `// Ignore and keep options null.`. `options` is never null there, and the error is now logged rather than ignored.
- **`TsvExporterTests.exportTsvWithBackslashLineSeparator`:** removed the setup that set a cell's value, since the exception is thrown before any rows are read.

**What I skipped**
- **Replacing the filter entirely:** the altitude reviewer suggested dropping univocity's `TsvWriter` for TSV and writing rows directly, escaping only tab, newline and carriage return. That would remove the filter and the new restriction on line separators. I didn't do it because the sandbox wouldn't let me read the library to confirm that its writer does nothing else we'd lose. It's the better long-term fix if someone can check that.
- **Import and export now disagree on TSV escaping:** the TSV importer (`SeparatorBasedImporter.java`) still treats `\` as an escape character. A cell like `C:\new` now exports unchanged, but re-importing it splits it at the `\n`. That's a design decision, and the existing TODO about an escaping setting points at it.
- **Inlining `DEFAULT_FORMAT`:** low value, and the code predates this change.
- **Reuse:** no existing helper or setting was found. That reviewer couldn't run Bash either, so its claim about univocity is unverified.
