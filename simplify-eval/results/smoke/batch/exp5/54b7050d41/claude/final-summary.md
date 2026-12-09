That was the reminder I set earlier, and it's no longer needed. All four agents finished and their fixes are already in the working tree.

There are four changes. In `XlsExporter`, the column-limit check now runs once per row instead of once per cell, and `getSpreadsheetVersion()` is called once instead of three times. Also in `XlsExporter`, the workbook is now closed in a `finally` block, so an export that fails a limit check doesn't leave temp files behind. In the Cypress test, a misnamed fixture is renamed.

None of this has been compiled or tested, because the Maven build needed approval and didn't run. Please run `mvn -pl main test` before committing. I set nothing else up to run later.
