# /simplify evaluation: 8b578e4d33

**Commit:** 8b578e4d33 Add generalized support for Apache Compress formats (#7497) Fixes #2741  
**Author:** Tom Morris, 2025-10-21  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

preserved, fails lint

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | FAIL |
| Unit tests | 33 run, 0 failed, 0 errors | 33 run, 0 failed, 0 errors |
| Smoke test | 16 passed, 0 failed | 16 passed, 0 failed |

Test filter: `com/google/refine/importing/*Test*.java,com/google/refine/io/*Test*.java` in modules `main,modules/core`

## What /simplify changed

```
 .../refine/importing/ImportingUtilitiesTests.java  |   3 +-
 .../refine/importing/ImportingUtilities.java       | 119 +++++++++------------
 2 files changed, 52 insertions(+), 70 deletions(-)
```

Saved as branch `simplify/8b578e4d33` (parent: the original commit). See the change with `git diff 8b578e4d33 simplify/8b578e4d33`, or check it out with `git checkout simplify/8b578e4d33`.

- Lines: +52 / -70 (net -18)
- Methods removed (3): ImportingUtilities.java: explodeZip(File,ObjectNode,ArrayNode,Progress,FileChannel); ImportingUtilities.java: explode7zip(File,ObjectNode,ArrayNode,Progress,FileChannel); ImportingUtilities.java: explodeArchiveFromInputStream(File,ObjectNode,ArrayNode,Progress,ArchiveInputStream)
- Methods added (2): ImportingUtilities.java: explodeRandomAccessArchive(File,ObjectNode,ArrayNode,Progress,Iterable<E>,IOFunction<E,InputStream>); ImportingUtilities.java: explodeArchiveStream(File,ObjectNode,ArrayNode,Progress,String,InputStream)
- Superclass changes: none
- Test files edited: main/tests/server/src/com/google/refine/importing/ImportingUtilitiesTests.java

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 15 refactoring(s)

- **Rename Method**: Rename Method public importArchive() : void renamed to public import7zArchive() : void in class com.google.refine.importing.ImportingUtilitiesTests (ImportingUtilitiesTests.java:310 -> ImportingUtilitiesTests.java:315)
- **Extract Method**: Extract Method private importArchive(filename String, mimeType String) : void extracted from public importArchive() : void in class com.google.refine.importing.ImportingUtilitiesTests (ImportingUtilitiesTests.java:310 -> ImportingUtilitiesTests.java:325)
- **Remove Method Annotation**: Remove Method Annotation @SuppressWarnings("unchecked") in method public importCompressedNonArchive() : void from class com.google.refine.importing.ImportingUtilitiesTests (ImportingUtilitiesTests.java:388 -> ImportingUtilitiesTests.java:397)
- **Extract Variable**: Extract Variable linecount : int in method public testImportCompressedFiles() : void from class com.google.refine.importing.ImportingUtilitiesTests (ImportingUtilitiesTests.java:504 -> ImportingUtilitiesTests.java:527)
- **Remove Method Annotation**: Remove Method Annotation @SuppressWarnings("unchecked") in method public importArchive() : void from class com.google.refine.importing.ImportingUtilitiesTests (ImportingUtilitiesTests.java:318 -> ImportingUtilitiesTests.java:315)
- **Extract Method**: Extract Method private explodeArchiveFromInputStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, archiveInputStream ArchiveInputStream) : void extracted from private explodeArchive(rawDataDir File, file File, mimeType String, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress) : boolean in class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:755 -> ImportingUtilities.java:861)
- **Extract Method**: Extract Method private explodeZip(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, fc FileChannel) : void extracted from private explodeArchive(rawDataDir File, file File, mimeType String, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress) : boolean in class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:755 -> ImportingUtilities.java:825)
- **Try With Resources**: Try With Resources try(InputStream stream2=urlConnection.getInputStream()) in method public retrieveContentFromPostRequest(request HttpServletRequest, parameters Map<String,String>, rawDataDir File, retrievalRecord ObjectNode, progress Progress) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:417 -> ImportingUtilities.java:415)
- **Rename Variable**: Rename Variable in : CompressorInputStream to ignored : CompressorInputStream in method public isCompressed(file File) : boolean from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:740 -> ImportingUtilities.java:740)
- **Rename Variable**: Rename Variable ais : ArchiveInputStream to ignored : ArchiveInputStream in method public isCompressed(file File) : boolean from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:745 -> ImportingUtilities.java:745)
- **Try With Resources**: Try With Resources try(BufferedInputStream in=new BufferedInputStream(new CompressorStreamFactory(true).createCompressorInputStream(is))) in method private explodeArchive(rawDataDir File, file File, mimeType String, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress) : boolean from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:779 -> ImportingUtilities.java:780)
- **Try With Resources**: Try With Resources try(FileChannel fc=fis.getChannel()) in method private explodeArchive(rawDataDir File, file File, mimeType String, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress) : boolean from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:799 -> ImportingUtilities.java:801)
- **Change Variable Type**: Change Variable Type in : CompressorInputStream to in : BufferedInputStream in method private explodeArchive(rawDataDir File, file File, mimeType String, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress) : boolean from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:781 -> ImportingUtilities.java:781)
- **Remove Class Modifier**: Remove Class Modifier static in class com.google.refine.importing.ImportingUtilities.Progress (ImportingUtilities.java:115 -> ImportingUtilities.java:118)
- **Try With Resources**: Try With Resources try(FileOutputStream fout=new FileOutputStream(destEntry)) in method protected untar(destDir File, inputStream InputStream) : void from class com.google.refine.io.FileProjectManager (FileProjectManager.java:191 -> FileProjectManager.java:190)

### /simplify output: 12 refactoring(s)

- **Rename Method**: Rename Method private explode7zip(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, fc FileChannel) : void renamed to private explodeRandomAccessArchive(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, entries Iterable<E>, openEntry IOFunction<E,InputStream>) : void in class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:843 -> ImportingUtilities.java:819)
- **Rename Method**: Rename Method private explodeArchiveFromInputStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, archiveInputStream ArchiveInputStream) : void renamed to private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void in class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:861 -> ImportingUtilities.java:839)
- **Change Variable Type**: Change Variable Type zf : SevenZFile to openEntry : IOFunction<E,InputStream> in method private explodeRandomAccessArchive(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, entries Iterable<E>, openEntry IOFunction<E,InputStream>) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:845 -> ImportingUtilities.java:823)
- **Change Variable Type**: Change Variable Type entry : SevenZArchiveEntry to entry : E in method private explodeRandomAccessArchive(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, entries Iterable<E>, openEntry IOFunction<E,InputStream>) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:846 -> ImportingUtilities.java:825)
- **Parameterize Variable**: Parameterize Variable zf : SevenZFile to openEntry : IOFunction<E,InputStream> in method private explodeRandomAccessArchive(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, entries Iterable<E>, openEntry IOFunction<E,InputStream>) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:845 -> ImportingUtilities.java:823)
- **Add Parameter**: Add Parameter entries : Iterable<E> in method private explodeRandomAccessArchive(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, entries Iterable<E>, openEntry IOFunction<E,InputStream>) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:843 -> ImportingUtilities.java:823)
- **Remove Parameter**: Remove Parameter fc : FileChannel in method private explode7zip(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, fc FileChannel) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:843 -> ImportingUtilities.java:819)
- **Localize Parameter**: Localize Parameter archiveInputStream : ArchiveInputStream to archiveInputStream : ArchiveInputStream<?> in method private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:862 -> ImportingUtilities.java:844)
- **Change Variable Type**: Change Variable Type archiveInputStream : ArchiveInputStream to archiveInputStream : ArchiveInputStream<?> in method private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:862 -> ImportingUtilities.java:844)
- **Add Parameter**: Add Parameter format : String in method private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:861 -> ImportingUtilities.java:843)
- **Add Parameter**: Add Parameter in : InputStream in method private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:861 -> ImportingUtilities.java:843)
- **Add Thrown Exception Type**: Add Thrown Exception Type ArchiveException in method private explodeArchiveStream(rawDataDir File, archiveFileRecord ObjectNode, fileRecords ArrayNode, progress Progress, format String, in InputStream) : void from class com.google.refine.importing.ImportingUtilities (ImportingUtilities.java:861 -> ImportingUtilities.java:843)

## The Claude run

- Outcome: success, 18 turns, 1.8 min, estimated cost $1.789
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Bash x9, Edit x8, Agent x4, Read x2, ScheduleWakeup x2
- Tool calls, inside reviewers: Read x6, Bash x5
- Permission denials (4): Bash: F=modules/core/src/main/java/com/google/refine/importing/ImportingUtilities.java; for s in Iterator SevenZArchiveEntry ZipArchiveEntry StreamingNotSupportedException ArchiveInputStream CompressorInputStream; do echo "$s: $(grep -c "\b$s\b" $F)"; done; Bash: ls; which mvn; ls ~/.m2/repository/org/openrefine 2>/dev/null | head; Bash: mvn -q -o -pl modules/core,main -am -Dtest=ImportingUtilitiesTests -Dsurefire.failIfNoSpecifiedTests=false -DskipTests=false -Dcheckstyle.skip -Djacoco.skip=true test 2>&1 | tail -40; Bash: mvn -q -o -pl modules/core,main -am -Dtest=ImportingUtilitiesTests -Dsurefire.failIfNoSpecifiedTests=false -Djacoco.skip=true test

### Reviewers (4)

- **Reuse review** (claude-opus-5-5): [report](claude/subagents/1-reuse-review.md), [transcript](claude/subagents/reuse-review-a159d12d42c01f5e3.jsonl)
- **Simplification review** (claude-opus-5-5): [report](claude/subagents/2-simplification-review.md), [transcript](claude/subagents/simplification-review-af3e8937b4bff4a73.jsonl)
- **Efficiency review** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review.md), [transcript](claude/subagents/efficiency-review-a7a11420c8abdc612.jsonl)
- **Altitude review** (claude-opus-5-5): [report](claude/subagents/4-altitude-review.md), [transcript](claude/subagents/altitude-review-a6b90ff6a03baba21.jsonl)

### Claude's final summary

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

