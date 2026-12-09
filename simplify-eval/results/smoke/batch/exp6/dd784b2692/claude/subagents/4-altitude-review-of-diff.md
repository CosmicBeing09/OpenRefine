# Altitude review of diff

I couldn't check the univocity jar. Bash was denied, and Read was denied for `~/.m2`, so `javap` and reading the sources jar were not possible. I could also only read files directly, so I couldn't search the rest of the repo for other TSV writers. What I say below about univocity internals comes from my memory of univocity-parsers 2.x and needs checking against the jar. The OpenRefine code was read directly.

**Findings**

1. **`main/src/com/google/refine/exporters/CsvExporter.java:120` and the `DoubleBackslashFilterWriter` class at :172-231.** The fix undoes univocity's escaping after the fact, by collapsing `\\` to `\` in the output stream, instead of not escaping in the first place.
   - **Cost:**
     - The filter can't tell backslashes that came from cell data apart from backslashes the writer emitted itself. Anything else the writer writes gets collapsed too, which is why the new line-separator restriction was needed (finding 2).
     - Every character goes through `writeChar` and then `out.write(int)` one at a time, unbuffered, on the whole export stream, including the HTTP response writer. Large exports slow down.
     - It adds about 60 lines of stateful code (`pendingBackslash`), plus flush/close handling.
     - It silently depends on univocity always emitting backslashes as exactly `\\`. If a univocity upgrade changes that, the export breaks.
   - **Alternative:** univocity has no setting to turn this off (as far as I recall), so drop `TsvWriter` for the TSV branch and write rows directly. Per cell, replace `\t`, `\n` and `\r` with `\\t`, `\\n` and `\\r`, join the cells with `'\t'`, and add `lineSeparator`. That is roughly 10 lines with no filtering. Nothing else univocity does matters here: leading/trailing whitespace trimming is already turned off (`:116-117`), and quoting isn't used for TSV. The existing `\t`, `\n` and `\r` escaping is kept exactly, backslashes are never doubled, and the line-separator restriction becomes unnecessary.

2. **`CsvExporter.java:113-115`.** It now throws an `IOException` if the line separator contains `\`.
   - **Cost:** This is a new user-visible failure that exists only to protect the output filter. It's a symptom of fixing this at the wrong layer. The check also reads `tsvSettings.getFormat().getEscapeChar()`, while the filter hard-codes `'\\'`. Those are two separate sources of truth that only agree by coincidence.
   - **Alternative:** With the direct writer from finding 1, the line separator is written verbatim and this check goes away.

3. **What univocity offers (from memory, unverified):**
   - **Changing the escape character (`TsvFormat.setEscapeChar`):** As I recall, `TsvWriter`'s private `append` checks for `\t`, `\n`, `\r` and the escape character, and writes `escapeChar` + `t`/`n`/`r`. Changing the escape character would therefore change how tabs and newlines are escaped (for example to `^t`) and break the existing `\t` `\n` `\r` output. Not a viable option.
   - **`setLineJoiningEnabled(true)`:** This only changes newline handling: it writes an escape plus the actual newline instead of `\n`. It does nothing for backslashes and changes the existing `\n`/`\r` output. Not viable.
   - **Subclassing `TsvWriter`:** `append` is private, so it can't be overridden. You would have to override the protected `processRow` and write to the protected `appender` yourself. That re-implements the writer while still depending on univocity internals, so it's worse than finding 1's direct writer.
   - **To verify:** run `javap -p` on `com.univocity.parsers.tsv.TsvWriter` and check whether `append` is private, and whether the backslash check uses `escapeChar` or a hard-coded `'\\'`.

4. **`main/src/com/google/refine/importers/SeparatorBasedImporter.java:152-159`.** The TSV importer uses a default `TsvParserSettings`, which still treats `\` as an escape: `\\` becomes `\`, and `\n` becomes a newline.
   - **Cost:** After this change, import and export no longer use the same TSV dialect. For example, a cell `C:\new` now exports as `C:\new`, and re-importing it gives `C:` + newline + `ew`. Because the fix only touches the exporter's output stream, the importer side is left out of view.
   - **Alternative:** Decide the TSV escaping rule once, at the TSV-format level, and apply it to both exporter and importer. The existing TODO at `CsvExporter.java:119` points the same way: an export option, possibly shared with an import option, controlling backslash escaping. That would also let users who depend on the old round-trippable output keep it.

**Bottom line:** the fix works, but it sits one layer too low, on the serialized output stream instead of where cells are encoded. A small direct TSV writer is simpler and faster, needs no line-separator restriction, and keeps the existing `\t` `\n` `\r` escaping.
