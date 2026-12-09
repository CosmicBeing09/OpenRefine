I applied the cleanups from all four reviews, but I couldn't compile or run the tests: both Maven commands were blocked for approval. So none of this is built or tested yet. Next steps are `./refine lint`, then `StandardReconConfigTests` and `FileProjectManagerTests`.

**Fixed:**
1. **Default written in two places** (raised by reuse, simplification and altitude): `STOPWORDS_PREF_KEY` and `DEFAULT_STOPWORDS_PREF` are now public on `StandardReconConfig`, and `ProjectManager.preparePreferenceStore` uses them instead of repeating `"stopwords"` and `"the,a,and,of,on,in,at,by"`.
2. **Two cache fields that only work as a pair** (simplification and efficiency): the two `volatile` fields are now one field holding a small record of the preference string and its parsed set. It's set in a single write, so a reader can't see the string from one update and the set from another.
3. **Wordy preference read**: the get, the ternary and the null check are now one `Objects.toString(prefs.get(KEY), DEFAULT)` call.
4. **Set built then copied**: the loop that filled a `HashSet` before `Set.copyOf` is now one stream ending in `Collectors.toUnmodifiableSet()`.
5. **Tests**: each test had `contains` checks that repeated what its `assertEquals(Set.of(...))` already proves, so I removed them. Two tests also created a `StandardReconConfigStub` just to call the static `breakWords`; they now call it directly. The three tests went from about 35 lines to 15.

`StandardReconConfig.java` went from 30 lines to 23 in this section, and the whole change is 25 lines added, 44 removed.

**Skipped:**
- **Removing the default from `preparePreferenceStore`** (altitude): the altitude review argued the default should be applied only where it's read, as other settings do. But this commit seeds it so that it shows up in the Preferences page and can be edited there, so removing it would change intended behaviour.
- **Every project also gets an unused copy of `stopwords`** (altitude): this comes from `ProjectMetadata.preparePreferenceStore` calling the workspace version, which predates this diff. Fixing it means changing code outside the diff.
- **Dropping the cache entirely** (simplification): parsing every time would be fine for an 8-word string, but the single-field cache is cheap and keeps the current behaviour.
- **Reading stop words once per `wordDistance` instead of twice** (efficiency): the second read costs about one map lookup per cell, too small to be worth changing.
- **Recompiling the `split("\\s+")` regex on every call** (efficiency): that line was already there before this diff.
- **Merging the three tests into one data-driven test** (simplification): they're short enough now that it wouldn't help much.
- **Third copy of the default in `FileProjectManagerTests`'s expected JSON**: tests that check saved output normally spell out the literal value.
