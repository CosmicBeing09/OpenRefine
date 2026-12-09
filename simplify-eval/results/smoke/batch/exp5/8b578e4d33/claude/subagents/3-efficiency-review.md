# Efficiency review

I found four efficiency issues in `/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp5/worktrees/8b578e4d33-192150/modules/core/src/main/java/com/google/refine/importing/ImportingUtilities.java`. The first is the one that matters.

1. **Lines 780–790 with 692 / 928–937: compressed non-archive files are opened and decoded twice.** For `.gz`, `.xz`, `.zst` and the like, `explodeArchive` now builds the decompressor and wraps it in a `BufferedInputStream`. When `createArchiveInputStream(in)` checks the archive signature, that buffer fills, so about 8 KB is actually decompressed and then thrown away. The method returns false, and `uncompressFile` reopens the file, parses the header again and builds a new decoder. That costs an extra file open, an extra decoder setup (XZ/LZMA allocate a dictionary of up to many MB, zstd-jni a native window) and the wasted 8 KB of decoding, on every compressed upload. Cheaper: decompress once. Call `ArchiveStreamFactory.detect(in)` with mark/reset on the buffered stream, and if it isn't an archive, write the same `in` straight to `file2`.

2. **Line 740 (`isCompressed`, called per file from `TextFormatGuesser:53`, including every extracted archive entry): it builds a full decoder just to get a yes/no.** The new xz and zstd-jni dependencies make each check allocate decoder buffers or native resources. Cheaper: `CompressorStreamFactory.detect(is)` and `ArchiveStreamFactory.detect(is)`, which only read the signature. That also removes the need for the new `StreamingNotSupportedException` catch at line 747.

3. **Lines 808–809: the archive format is detected twice (this already existed; the diff keeps it).** `detect(is)` already returned `format`, yet `createArchiveInputStream(is)` detects again, which includes trying a 512-byte tar header. Cheaper: `createArchiveInputStream(format, is)`.

4. **Line 781: tar.gz pays for an extra buffer copy (minor).** `TarArchiveInputStream` reads in 512-byte records, which are smaller than the `BufferedInputStream` buffer, so the whole decompressed stream gets copied one extra time. The wrapper is only there for mark/reset during detection. Cheaper: detect on a small buffered prefix, or pass the format explicitly as in item 3 so the extraction itself doesn't need the wrapper.

I found nothing to flag in `explodeZip`, `explode7zip`, `FileProjectManager` or `DefaultImportingController` (that file only gains TODO comments).
