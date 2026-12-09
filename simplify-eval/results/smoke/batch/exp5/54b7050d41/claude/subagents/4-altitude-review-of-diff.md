# Altitude review of diff

I found four altitude issues in this diff.

1. **ExportRowsCommand.java:150-152.** The catch block puts back two headers by hand, but the response may already be committed by then.
   - **Cost:** The try block sets `Content-Type`, `Content-Security-Policy`, `Content-Disposition` and the character encoding. The catch puts back only two of them. Writer exporters (CSV, SQL) stream as they go, so a `SqlExporterException` thrown from `SqlInsertBuilder` partway through may come after the response is committed. Then the header resets and `sendError` do nothing (or throw `IllegalStateException`), and the user downloads a truncated file that looks valid.
   - **Fix:** Guard with `if (!response.isCommitted()) { response.reset(); ... sendError } else { throw ... }`. `reset()` clears all the headers in one call, so they don't need to be listed. Better still, set the download headers only after the exporter has validated its inputs, so an expected error can't arrive after the headers are sent.

2. **XlsExporter.java:112-114.** The column-limit check is done per cell, inside the cell loop of every row.
   - **Cost:** The column count is the same for every row, yet it is re-checked for every cell, and the check only fires after `createRow` and up to `maxColumns-1` `createCell` calls. The `i == maxColumns-1` condition is a leftover from the old "write an error into the cell" approach.
   - **Fix:** Check `cells.size() > maxColumns` once, at the top of `addRow` before `createRow`, or once on the header row in `startFile`/the first `addRow`.

3. **XlsExporter.java:156-161.** The new throw paths skip `wb.close()`.
   - **Cost:** `SXSSFWorkbook` creates temp files on disk. Every export rejected by a limit check now leaks those files and the workbook.
   - **Fix:** Wrap the export in try-with-resources, or `try { ... } finally { wb.close(); }`.

4. **ExportRowsCommand.java:146 (left unchanged).** The "Unknown exporter type" branch still calls `respondException` (a JSON response) on a response whose download headers are already set.
   - **Cost:** This is a second error path that bypasses the new handling.
   - **Fix:** `throw new ExporterException("Unknown exporter type")` so it goes through the same catch.

**Checked, no change needed:** `ExportProjectCommand` doesn't use any exporter, so `ExporterException` isn't relevant there. `SqlExporterException` now extends `ExporterException`, so every existing SQL throw site is already covered. No other command sets `Content-Disposition`.
