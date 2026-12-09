# Efficiency review of diff

I found five efficiency issues in the changed lines. Nothing here affects correctness, and the changes are mostly sound: moving the `getSpreadsheetVersion()` lookups out of the per-row path is an improvement, and `String.format` only runs when an error is thrown.

1. **`main/src/com/google/refine/exporters/XlsExporter.java:111-114`.** The column-count check runs inside the cell loop, after the row and 255 cells have already been created.
   - **Cost:** about 256 POI cell allocations before every column error. Each row also re-tests `i == maxColumns-1 && cells.size() > maxColumns` for every cell.
   - **Fix:** check `cells.size() > maxColumns` once before `s.createRow`. Better still, check the column count in `startFile`, before any rows are serialised.

2. **`XlsExporter.java:106`.** The row limit is only hit after `maxRows` rows have been built.
   - **Cost:** for XLS, about 65k rows are built in memory in an `HSSFWorkbook` and then thrown away.
   - **Fix:** before streaming, do a cheap count of the filtered rows, or short-circuit when the number of project rows plus the header is at or below `maxRows`. Throw before any workbook rows are built.

3. **`XlsExporter.java:155-160`.** The new mid-export exceptions skip `wb.close()`.
   - **Cost:** if `SXSSFWorkbook` (XLSX) fails partway, its temp files are left on disk and its buffers stay in memory.
   - **Fix:** use try/finally (or try-with-resources) with `wb.close()`, plus `dispose()` for SXSSF.

4. **`main/tests/server/src/com/google/refine/exporters/XlsExporterTests.java` (`test65535Rows`, `test65536Rows`).** These tests build grids of about 65k rows, export them, and read the full workbook back.
   - **Cost:** seconds of runtime and tens of MB per test.
   - **Fix:** spy or override `getSpreadsheetVersion()` (package-private) or inject a small limit, then test the boundary with about 10 rows.

5. **`main/tests/server/src/com/google/refine/exporters/XlsxExporterTests.java` (`test65536Rows`).** This builds 65,536 rows and parses them back with a full-DOM `XSSFWorkbook`, the costliest test in the diff. It also tests no limit, since the XLSX limit is 1,048,576 rows.
   - **Fix:** drop it, or use a small grid and check that no exception is thrown. If reading back is still needed, use a streaming reader or just check the last row number.

I couldn't open the Cypress test diff because Bash was denied for that command, so it isn't reviewed.
