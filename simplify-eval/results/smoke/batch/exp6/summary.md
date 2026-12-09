# /simplify batch: OpenRefine

- Targets: bcc2499e39 3f63cedb4b 143cdf784c dd784b2692 eede678f5d
- Claude Code 2.1.337 (Claude Code), model: claude-opus-5-5, effort: high, MCP: none (--strict-mcp-config), user settings: loaded
- Checks: lint + unit tests + smoke test; RefactoringMiner: /Users/moul7361/Desktop/AI-Agents/tool/RefactoringMiner/build/distributions/RefactoringMiner-3.0.11/bin/RefactoringMiner
- Started: 2026-12-08 03:17

## Totals

- Commits selected: 5; evaluated: 5; skipped: 0; failed, timed out or interrupted: 0; pending: 0
- /simplify changed code in 5 of 5 evaluated commits
- Behaviour: preserved 5, REGRESSION 0, baseline already failing 0, not checked 0
- Lines changed by /simplify: +130 / -182; methods removed 6, added 2
- RefactoringMiner: 44 refactorings in the upstream commits, 24 in the /simplify outputs (Change Attribute Type x5, Extract Variable x5, Change Parameter Type x4, Modify Method Annotation x3, Inline Method x2, Replace Conditional With Ternary x1, Modify Attribute Annotation x1, Remove Attribute Annotation x1, Rename Variable x1, Extract Attribute x1)
- Claude: 3.9 min in total, estimated cost $7.63
- Models seen: main agent claude-opus-5-5; reviewers claude-opus-5-5; model warnings in 0 commit(s)
- Saved branches: simplify/bcc2499e39, simplify/3f63cedb4b, simplify/143cdf784c, simplify/dd784b2692, simplify/eede678f5d

## Commits

| # | Commit | Subject | Verdict | Lines (+/-) | RM upstream | RM /simplify | Tests before -> after | Cost |
|---|---|---|---|---|---|---|---|---|
| 1 | [bcc2499e39](bcc2499e39/report.md) | Fix scatterplot facet. Fixes #4926 (#7668) | preserved | +24/-31 | 33 | 14 | 41 run, 0 failed, 0 errors -> 41 run, 0 failed, 0 errors | $2.08 |
| 2 | [3f63cedb4b](3f63cedb4b/report.md) | Preserve escaped backslash expressions across all susceptibl | preserved | +50/-82 | 9 | 3 | 215 run, 0 failed, 0 errors -> 215 run, 0 failed, 0 errors | $2.015 |
| 3 | [143cdf784c](143cdf784c/report.md) | Wikibase: Clean up unused constants and dead code in ItemReq | preserved | +19/-38 | 1 | 2 | 112 run, 0 failed, 0 errors -> 112 run, 0 failed, 0 errors | $1.323 |
| 4 | [dd784b2692](dd784b2692/report.md) | Don't escape backslashes for TSV export. Fixes #7704 (#7711) | preserved | +27/-27 | 1 | 3 | 47 run, 0 failed, 0 errors -> 47 run, 0 failed, 0 errors | $1.398 |
| 5 | [eede678f5d](eede678f5d/report.md) | Wikibase: Skip quantity amounts with extreme exponents | preserved | +10/-4 | 0 | 2 | 204 run, 0 failed, 0 errors -> 204 run, 0 failed, 0 errors | $0.818 |
