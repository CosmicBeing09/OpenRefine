# Efficiency review

Nothing here is a material efficiency problem.

**Hot path.** `breakWords` has only one production caller: `wordDistance(String, String)` at `StandardReconConfig.java:724-725`. That runs once per reconciled cell that has a candidate name, from `computeFeatures` (line 707). So each such cell calls `getStopWords()` twice. The other callers are tests.

**What `PreferenceStore.get` costs.** It is a plain, unsynchronized `HashMap.get` (`PreferenceStore.java:67-68`). There is no I/O, lock or parsing. When the value is a `String`, `toString()` returns the same object. The cached string is that same object too, so the `equals` check returns at the reference check without comparing characters. The only time it re-parses the string into a set is when the preference value actually changes.

Small, optional points:
1. **`StandardReconConfig.java:724-725`**: `getStopWords()` runs twice per `wordDistance` call. The cost is 2 HashMap lookups, 2 volatile reads and a string compare per cell, which is tiny next to the existing `toLowerCase()`, regex `split("\\s+")` and new `HashSet` in `breakWords`, and the network call to the reconciliation service. If you want to trim it, call `getStopWords()` once in `wordDistance` and pass the set to both `breakWords` calls.
2. **`StandardReconConfig.java:767-768`**: the two separate volatile writes mean racing threads might each rebuild the set once after the preference changes. That is about 8 items of work, once per change, so it doesn't matter. Storing one immutable holder object (pref string plus set) in a single volatile would remove it and also save one volatile read per call.
3. **`StandardReconConfig.java:776`** (existing code, not from this diff): `split("\\s+")` compiles a regex on every call. If this path ever matters, a `static final Pattern` would be a bigger win than either change above.

The diff adds no blocking work and no long-lived closures.
