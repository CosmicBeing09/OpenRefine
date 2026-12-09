# RefactoringMiner: dd784b2692 Don't escape backslashes for TSV export. Fixes #7704 (#7711)

| Analysis | Refactorings | Types |
|---|---|---|
| Original commit dd784b2692 (vs its parent) | 1 | Rename Method x1 |
| /simplify, Claude Code 2.1.81, claude-sonnet-4-6 (run dd784b2692-20261207-023108) | 0 | none |
| /simplify, Claude Code 2.1.337, claude-opus-5-5 (run dd784b2692-20261207-024200) | 2 | Inline Method x1, Extract Variable x1 |

## Original commit dd784b2692 (vs its parent)

Commit `dd784b2692`: 1 refactoring(s) detected.

- **Rename Method**: Rename Method public exportTsvWithComma() : void renamed to public exportTsvWithTab() : void in class com.google.refine.exporters.TsvExporterTests
  - before: TsvExporterTests.java:133, after: TsvExporterTests.java:134

## /simplify, Claude Code 2.1.81, claude-sonnet-4-6 (run dd784b2692-20261207-023108)

Commit `c48d3fe6e5`: 0 refactoring(s) detected.


## /simplify, Claude Code 2.1.337, claude-opus-5-5 (run dd784b2692-20261207-024200)

Commit `9eecfbdcc3`: 2 refactoring(s) detected.

- **Inline Method**: Inline Method private writeChar(c char) : void inlined to public write(cbuf char[], off int, len int) : void in class com.google.refine.exporters.CsvExporter.DoubleBackslashFilterWriter
  - before: CsvExporter.java:211, after: CsvExporter.java:180
- **Extract Variable**: Extract Variable end : int in method public write(cbuf char[], off int, len int) : void from class com.google.refine.exporters.CsvExporter.DoubleBackslashFilterWriter
  - before: CsvExporter.java:187, after: CsvExporter.java:186

