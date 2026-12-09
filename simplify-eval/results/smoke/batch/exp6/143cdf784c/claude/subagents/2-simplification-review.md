# Simplification review

I found five simplification issues in this diff. The highest-cost one is the duplicated warning-construction blocks. The removed constants are not referenced from any Java or JS code, but their message strings remain in the translation files and in one test, so those leftovers are now dead.

1. **`ItemRequiresScrutinizer.java:107-131`: the two warning blocks are near-copies.** They differ only in the warning type for the multi-value case (`newItemRequirePropertyType` vs `newItemRequireValuesType`). The other 10 lines are identical: construction, the three `setProperty` calls, the `item_entity` block and `addIssue`.
   - **Simpler form:** pick the type first, then build the warning once:
     ```java
     String type;
     if (!map.containsKey(pid)) type = newItemRequirePropertyType;
     else if (raiseWarning(...)) type = newItemRequireValuesType;
     else continue;
     if (itemList.size() == 1) type = newItemRequireValueswithSuggestedValueType;
     // build the warning once
     ```
     A private `addRequiresIssue(type, propertyId, pid, itemList, entityId)` helper would also work.
   - **Cost:** about 12 duplicated lines. This diff already had to make the same edit in two places (the `isNew()` ternary and the severity), and any future change risks drifting between the two.

2. **`ItemRequiresScrutinizer.java:106` vs `109, 115-116, 121, 127-128`: unused local alias.** Line 106 creates a local `itemList`, but it is only used at line 119. The other lines still read `constraint.itemList`.
   - **Simpler form:** use `itemList` everywhere (and do the same for `itemRequiresPid`).
   - **Cost:** two names for the same value, which makes the lines longer and noisier.

3. **`extensions/wikibase/module/langs/translation-*.json` (9 files): orphaned message keys.** The `warnings-messages/existing-item-requires-*` title/body keys for all three removed types are still there, e.g. `translation-en.json:213-218`. Nothing in `module/scripts` references them, and the backend can no longer emit those types.
   - **Simpler form:** delete the 6 keys from `translation-en.json`; Weblate will drop them from the other languages.
   - **Cost:** translators keep being asked to translate dead strings, and the files suggest a feature that no longer exists.

4. **`extensions/wikibase/tests/src/org/openrefine/wikibase/commands/PreviewWikibaseSchemaCommandTest.java:153-172`: the test can no longer fail.** The flags and `if` branches match the `existing-item-requires-*` aggregation IDs, which can no longer be produced. So `assertFalse(...)` at lines 171-172 always passes, and the label assertions inside the branches never run.
   - **Simpler form:** replace the loop and flags with a single assertion that no warning's `aggregationId` starts with `new-item-requires`, or that no warnings come from this scrutinizer at all.
   - **Cost:** about 20 lines of dead test logic that look like coverage but check nothing.

5. **`ItemRequiresScrutinizer.java:88-97` (pre-existing, next to the diff): manual get-or-create.** The `containsKey`/`get`/`new HashSet`/`put` sequence and the `values` declared outside the `if` can be one line:
   ```java
   propertyIdValueValueMap.computeIfAbsent(pid, k -> new HashSet<>()).add(value);
   ```
   - **Cost:** 8 lines instead of 1, plus a variable declared wider than it needs to be.

The remaining `newItem*` constant names keep the "new" prefix even though "existing" no longer exists. They are left as they are because the strings are used as i18n keys and in aggregation IDs.
