# Simplification review

I found 7 simplification issues in the diff, all in `ImportingUtilities.java` apart from the last one, which is in the tests.

1. **Lines 825–859 (`explodeZip` / `explode7zip`): copy-paste with small differences.** The two methods are the same loop: check for cancel, skip directories, call `processArchiveEntry`, append the result. Only the iteration style and the entry type differ. The simpler form is one helper that takes the entries as an `Iterable<? extends ArchiveEntry>` plus a function that opens each entry's stream. Cost: about 15 duplicated lines, and the copies have already drifted. The 7z version closes each entry stream with try-with-resources; the zip version does not.

2. **Lines 783–785 and 809–811: the same block appears twice.** Both sites open an `ArchiveInputStream` in a try-with-resources and pass it to `explodeArchiveFromInputStream`. The simpler form is for `explodeArchiveFromInputStream` to take a plain `InputStream` and open and close the archive stream itself. Cost: two copies of the setup and closing code.

3. **Lines 782–790: unnecessary nesting.** The code is `try { try (ArchiveInputStream ...) {...} return true; } catch (ArchiveException e)`. A single try-with-resources with that catch does the same thing. Line 781 also keeps a trailing `;)`, while the rest of the diff removes those. Cost: one extra nesting level in a method that already goes about 5 deep.

4. **Lines 801–816: the catch covers more than it needs to.** `catch (ArchiveException ex)` wraps all three branches, but only `createArchiveInputStream` at line 809 can throw it. Moving the catch to that branch would show which call fails. Cost: you have to read the whole block to find where the exception comes from.

5. **Lines ~743–347 of the diff (`isCompressed`): an extra catch.** The new `catch (StreamingNotSupportedException)` that returns true exists only because a stream is built just to test the format. Calling `ArchiveStreamFactory.detect(is)` and returning true would recognise 7z as well, with no special case. Cost: an extra catch branch with its explaining comment, plus a stream that is created only to be thrown away.

6. **Same method, line 740: unused import kept alive.** The variable is renamed to `ignored` and never used, so the `CompressorInputStream` import exists only for it. `CompressorStreamFactory.detect(is)` would remove both. Cost: a dummy resource and a dependency that adds nothing.

7. **`ImportingUtilitiesTests.java`: half-done cleanup and noise.**
   - The diff switches some `Assert.assertX` calls to the static imports, but lines 129, 132, 171 and 177 still use `Assert.`. This mixed style is the only reason `import org.testng.Assert` stays.
   - There is a stray blank line before `declaredMimeType`.
   - The `importArchive` Javadoc says "zip or 7z", but the method also runs for tar.gz.

   Cost: inconsistent style and a misleading doc comment.
