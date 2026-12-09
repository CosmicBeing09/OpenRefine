# Efficiency review

I found one inefficiency worth fixing. It was already there before this diff, which didn't change it. The rest are minor.

1. **ItemRequiresScrutinizer.java:102-104**: the constraints are fetched and parsed again for every property of every new entity in the batch.
   - **Cost:** For each new entity, each property calls `_fetcher.getConstraintsByType` once. That call looks the property up in the cache, runs two stream filters over all of the property's constraint statements, and builds a new list. Then each matching statement is turned into a new `ItemRequiresConstraint` by reading all its qualifiers. In a batch of N new items using the same P properties, this happens N×P times, though the result for a given property never changes during the batch.
   - **Cheaper alternative:** keep a per-scrutinizer `Map<PropertyIdValue, List<ItemRequiresConstraint>>` and fill each entry once with `computeIfAbsent`. `FormatScrutinizer._patterns` / `getPattern` (FormatScrutinizer.java:62, 98-110) already does exactly this.

2. **ItemRequiresScrutinizer.java:91-97**: the map is checked with `containsKey`, then read with `get`, then written with `put` even when the set is already in it. That is three hash lookups where one would do.
   - **Cheaper alternative:** `propertyIdValueValueMap.computeIfAbsent(pid, k -> new HashSet<>()).add(value)`.
   - **Cost:** small, a few extra hash operations per added statement. Fold it in if you're editing nearby.

3. **ItemRequiresScrutinizer.java:107-130 and 143**: small repeated work inside the loop. It isn't worth a separate fix and would mostly disappear with finding 1.
   - **Map lookups:** `containsKey(itemRequiresPid)` at line 107 is followed by `raiseWarning`, which calls `get(itemRequiresPid)` again for every element of `itemList` (line 143). One `get` before the loop would do.
   - **List size:** `constraint.itemList.size() == 1` is checked twice per branch.
   - **Warning setup:** the code that builds a `QAWarning` and sets its properties is duplicated in both branches. That is a reuse problem rather than wasted work.

The diff itself only changed which warning type and severity are chosen, and it added no wasted work. The early return when `!update.isNew()` already skips the whole method for existing items.
