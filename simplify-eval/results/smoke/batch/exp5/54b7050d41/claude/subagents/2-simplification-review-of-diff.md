# Simplification review of diff

I found five simplification issues, all on lines the diff changed.

1. **`main/src/com/google/refine/exporters/XlsExporter.java:111-115`**: the too-many-columns check sits inside the per-cell loop, and it runs only after `createCell` (and after `createRow` plus the `rowCount` increment).
   - **Cost:** A per-row condition is tested once per cell. It needs the odd `i == maxColumns - 1` test, it creates a row and cell that are thrown away, and the `else` after `throw` adds a nesting level around the whole cell-filling body.
   - **Fix:** Put `if (cells.size() > maxColumns) throw ...` before `createRow`, next to the row-limit check. Then drop the `if/else` from the loop so its body moves up one level.

2. **`XlsExporter.java:78-80`**: `getSpreadsheetVersion()` is called three times in a row.
   - **Cost:** Small, but the same thing is computed three times.
   - **Fix:** Use `SpreadsheetVersion v = getSpreadsheetVersion();` and read the three limits from `v`, or use `v` directly in the checks.

3. **`XlsExporter.java:130-135`**: the oversize-text check runs after `createCell`.
   - **Cost:** A cell is created only to be thrown away. This is minor, because the row is abandoned anyway.
   - **Fix:** Optional. Once finding 1 is fixed this matters less. You could also check text length before `createCell`.

4. **`main/tests/cypress/cypress/e2e/project/project-header/export_project.cy.js:111-158`**: the three new tests repeat the same four steps (load project, click export, `triggerLoadEvent`, click 'Excel (.xls)'). Only the fixture and the expected error text change. The old tests in this file repeat the same pattern.
   - **Cost:** About 30 duplicated lines, and each new error case copies them again. Also, the oversize-cell test names its fixture `TALL_FIXTURE`, copied from the rows test, which is misleading.
   - **Fix:** Add a helper such as `exportXlsExpectingError(fixture, msg)`, or loop over a table of `{name, fixture, msg}` entries. Rename the fixture to `LONG_CELL_FIXTURE`.

5. **`main/tests/server/src/com/google/refine/exporters/XlsExporterTests.java:178-182` and `XlsxExporterTests.java:223-228`**: `testOversizeCell` is the same code in both classes.
   - **Cost:** The same test is kept in two places.
   - **Fix:** Low priority, because the classes already duplicate `CreateGrid`. Moving the test into a shared base class or a TestNG data provider would remove the copy.

The changes to `ExportRowsCommand`, `ExporterException` and `SqlExporterException` add no unnecessary complexity.
