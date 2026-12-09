I've applied the cleanups, but they haven't been compiled or tested. Both Maven attempts (`mvn ... -Dtest=ImportingUtilitiesTests test`) needed approval and didn't run, so please run that before committing. The changes are uncommitted: 2 files, 52 lines added, 70 removed.

**What changed, in `ImportingUtilities.java`:**
- **One loop for zip and 7z:** `explodeZip` and `explode7zip` were nearly identical and had already drifted apart, since the zip version never closed each entry's stream. They are replaced by one generic helper, `explodeRandomAccessArchive`, which takes the entries plus a function that opens each one. Zip entry streams are now closed the same way 7z ones were.
- **Archive stream opened in one place:** `explodeArchiveFromInputStream` is now `explodeArchiveStream(..., format, in)`. It opens and closes the archive stream itself, which removes two copies of the same setup code. It also uses the format that was already detected, so the format isn't detected a second time.
- **Less nesting:** the compressed-file branch went from nested `try { try (...) }` to a single try-with-resources. The `ArchiveException` catch in the uncompressed branch now wraps only the generic-stream case, the one place it can be thrown.
- **`isCompressed` reads the file signature only:** it now calls `CompressorStreamFactory.detect` and `ArchiveStreamFactory.detect` instead of building a full decoder just to get a yes/no. That makes the new `StreamingNotSupportedException` catch unnecessary, so I removed it. Unused imports are gone.

**In `ImportingUtilitiesTests.java`:** I removed a stray blank line and corrected the `importArchive` Javadoc, which said "zip or 7z" although the method also runs for tar.gz.

**Skipped:**
- **Decompressing once instead of twice:** compressed files that aren't archives are still opened and decompressed twice, once in `explodeArchive` and again in `uncompressFile`. Fixing that means restructuring `postProcessRetrievedFile`, which is well outside this diff.
- **Extra buffer copy for tar.gz:** a minor cost; the buffer is still needed so the format can be detected in the compressed branch.
- **The old zip magic-byte check in `isCompressed`:** reviewers thought `detect()` might make it unnecessary, but it's there for zips using unsupported compressors (PPMD), so I left it rather than risk changing behaviour.
- **`FilenameUtils.getExtension` in the test:** a trivial swap that doesn't give the same result as the current code.
- **Mixed `Assert.` and static-import style in the test:** this was already there before the change.
- **The duplicate path-escape check in `FileProjectManager`:** also already there, outside this diff. Its message still says "Zip archives…" while `allocateFile`'s now says "Archives…".
