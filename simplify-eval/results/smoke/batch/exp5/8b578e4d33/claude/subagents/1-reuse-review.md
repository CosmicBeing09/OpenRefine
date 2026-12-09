# Reuse review

I found one real reuse problem in the new code, plus one minor note. Neither needs much work to fix.

1. **`ImportingUtilities.java` ~line 825–857, `explodeZip` and `explode7zip`.** These two new methods are copies of each other: open a file over `fc.position(0)`, loop over the entries, check `progress.isCanceled()`, skip directories, call `processArchiveEntry`, then `JSONUtilities.append`. Only the archive type differs (`ZipFile` vs `SevenZFile`). The copies have already drifted apart: the 7z version closes each entry's stream with try-with-resources, but the zip version passes `zf.getInputStream(entry)` straight through and never closes it. The fix is one shared loop that takes the entries plus a function that opens each entry's stream, in the style of the existing `explodeArchiveFromInputStream` (line ~861). Cost: about 15 duplicated lines, and the cancel and close behaviour can keep drifting with every future special-cased format.

2. **`ImportingUtilitiesTests.java` ~line 101 (minor).** The test works out the file suffix by hand with `filename.substring(filename.lastIndexOf("."))`. Commons-io is already used in this test (`FileUtils`), and its `FilenameUtils.getExtension` does the same job. Cost: trivial; neither version handles a double extension like `.tar.gz` (both give `.gz`).

**Pre-existing, outside the diff:** `FileProjectManager.java` lines 177–179, right next to the edited `getNextEntry` line, has its own path-escape check. It is a second copy of the CVE-2018-19859 check inside `ImportingUtilities.allocateFile` (line ~547). This diff renamed `allocateFile`'s error to "Archives with files escaping…", but `FileProjectManager` still says "Zip archives…". So the two copies now give different messages, and a future security fix would have to be made in both places. A shared path-check helper would fix that, but it isn't part of this change.

Nothing else in the diff re-implements an existing helper. The generic stream path is correctly shared through `explodeArchiveFromInputStream`, and the other changes are cleanups such as try-with-resources and replacing the deprecated `getNextTarEntry`.
