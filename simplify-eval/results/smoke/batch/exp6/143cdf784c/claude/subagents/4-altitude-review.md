# Altitude review

The cleanup is only half done. The Java dead code is gone, but the three removed warning types still have translation strings and a test that names them.

1. **`extensions/wikibase/module/langs/translation-en.json:213-218`**: orphaned translation strings. The six `warnings-messages/existing-item-requires-*/title|body` keys belong to the three removed types, and `warnings-renderer.js:56,85-86` builds keys only from `warning.type`, so nothing can display them now. The same orphans are in translation-ca, cs, fr, it, ja, ta and tr (6 keys each) and translation-es (4 keys). **Cost:** translators on Weblate keep being asked to translate 6 strings no user will see, across 9 files. They also suggest to future readers that existing items get these warnings. Fix: delete the 6 keys from translation-en.json; the other languages normally follow when Weblate syncs.

2. **`extensions/wikibase/tests/src/org/openrefine/wikibase/commands/PreviewWikibaseSchemaCommandTest.java:153-172`**: this test can no longer fail. `testWarningData` hard-codes the removed type strings and asserts they never appear. After this change no code can produce them, so the test passes whatever the code does. **Cost:** it looks like coverage of the "existing item gets no item-requires warning" behaviour but checks nothing. It's also the last place in the code that names the removed types, so it's the one place the diff should have updated. Fix: either assert on the `new-item-requires-*` types, or check directly that the existing-item edit produces no ItemRequires warning. Then rename the `existingitemrequires…` flags.

3. **`extensions/wikibase/src/org/openrefine/wikibase/qa/scrutinizers/ItemRequiresScrutinizer.java:26-28`** (minor): the remaining constants still carry a `newItem…` / `new-item-` prefix. With no existing-item version left, the prefix no longer tells anything apart. I don't recommend renaming them. The type strings are i18n keys and `aggregationId` prefixes, so a rename would touch every translation file. Leaving them is the right depth; this is just a note.

4. **Other scrutinizers: nothing like this elsewhere.** Only ItemRequiresScrutinizer returns early on `!isNew()`.
   - `MultiValueScrutinizer.java:51-70` has a real if/else on `isNew()`, and its `existing_type` (line 19) is still emitted and tested (`MultiValueScrutinizerTest.java:110`).
   - `NewEntityScrutinizer.java:89,160` and `FileNameScrutinizer.java:82` are ordinary positive branches.

   **Cost:** none.

5. **No general mechanism exists.** Nothing checks that every `warnings-messages/<type>` key matches a type constant some scrutinizer actually emits, which is how these orphans got past review. A small test that compares the type constants against the keys in `translation-en.json` would catch it in both directions. **Cost:** this will happen again on the next warning-type removal. Adding that test is optional and beyond this PR's scope.

Bash was cut off before I could see the diff to `ItemRequiresScrutinizerTest.java`, so that file isn't reviewed here.
