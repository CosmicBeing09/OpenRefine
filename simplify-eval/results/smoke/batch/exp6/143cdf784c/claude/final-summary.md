I've applied three cleanups but haven't tested them. The permission prompt blocked both the Maven test run and the JSON check, and I haven't run `./refine lint` either.

**Fixed:**
1. **Duplicate warning code** (`ItemRequiresScrutinizer.java:99-118`): removing the existing-item branches left two almost identical warning-building blocks. Now the branches only pick the warning type (or `continue`) and the warning is built once. It also uses the `itemList` local consistently instead of mixing it with `constraint.itemList`.
2. **Manual map filling** (`ItemRequiresScrutinizer.java:84-91`): the `containsKey`/`get`/`new HashSet`/`put` steps are replaced by one `computeIfAbsent(...).add(...)` call.
3. **Unused translation strings** (`translation-en.json`): I removed the 6 `warnings-messages/existing-item-requires-*` title/body keys. Nothing can produce those warning types any more, so nothing can show these strings. The other 8 language files still have them; normally Weblate drops them after the English ones are gone.

**Skipped:**
- **`PreviewWikibaseSchemaCommandTest.testWarningData`**: it asserts that the removed `existing-item-requires-*` IDs never appear, so it now always passes. Fixing it means deciding what the test should check, which is beyond this cleanup.
- **Caching constraints per property:** this is the pattern `FormatScrutinizer._patterns` uses. The slowness was already there before this diff.
- **Reusing `EditScrutinizer.findValues`** in the `ItemRequiresConstraint` constructor, and sharing the map-building code with `ConflictsWithScrutinizer`: both predate this diff and fall outside the changed lines.
- **Renaming the remaining `newItem*` constants:** their strings are translation keys and warning IDs, so a rename would touch every translation file.
- **A test checking translation keys against warning types:** it would catch this kind of leftover next time, but it's a separate piece of work.

To verify, run `./refine lint` and then `mvn -pl extensions/wikibase test -Dtest=ItemRequiresScrutinizerTest,PreviewWikibaseSchemaCommandTest`.
