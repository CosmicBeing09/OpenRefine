# Reuse review of diff

I found no real reuse problems in this diff. The new code doesn't rebuild anything the codebase already has.

What I checked:

- **`ExporterException` (new, `modules/core/src/main/java/com/google/refine/exporters/ExporterException.java`)**: The core and main sources had no exporter exception base class before this. The only related class, `SqlExporterException`, now extends the new class instead of sitting beside it, which is the right move.
- **`ExportRowsCommand.java` lines 147-161 (the error branch)**: I compared it against the response helpers in `modules/core/src/main/java/com/google/refine/commands/Command.java` (`respondCodeError`, `respondException`, `respondStatusError`). All of those write JSON. This branch deliberately sends a plain HTML/HTTP error after streaming has started, and the code comment says so. Calling those helpers instead would change what the client receives, so writing it by hand is justified.
- **`CreateGrid` / `CreateColumns` in `XlsExporterTests` and `XlsxExporterTests`**: These copies already existed in all eight exporter test classes (Csv, Tsv, Html, Ods, Templating, Xls, Xlsx). The diff only calls them and adds no new copy, so it's outside the scope of this review. Moving them into `RefineTest` would be a separate cleanup.

One minor point, which I'd lean towards not acting on:

- **File:** `main/tests/server/src/com/google/refine/exporters/XlsxExporterTests.java`, around lines 223-228.
- **Summary:** `testOversizeCell` is copied line for line from the new `XlsExporterTests.testOversizeCell`.
- **Cost:** If the cell-limit behaviour changes, there are two places to update. That's small.
- **Fix:** You could put it in a shared helper or parameterize it over `xml=true/false`. But the two classes don't share a parent class beyond `RefineTest`, and keeping each test class self-contained follows the existing pattern, so leaving it as is is reasonable.
