# Simplification review

I found 7 simplification issues in the diff (24084c8f4..4b08a2ae4).

**StandardReconConfig.java**

1. **Line 744 vs ProjectManager.java:657: the default list is written in two places.** `"the,a,and,of,on,in,at,by"` appears in both files, and the key `"stopwords"` is also typed out in ProjectManager. Simpler form: make `STOPWORDS_PREF_KEY` and `DEFAULT_STOPWORDS_PREF` package-visible or public, and have ProjectManager use them (`ps.put(StandardReconConfig.STOPWORDS_PREF_KEY, StandardReconConfig.DEFAULT_STOPWORDS_PREF)`). Cost: someone could change one copy and not the other. The copy in FileProjectManagerTests.java (around line 88) makes it three.

2. **Lines 749-753: three statements to read one value.** The code gets the value as an Object, converts it with a ternary, then fills in the default with an `if`. Simpler form: `String stopwordsPref = Objects.toString(prefs.get(STOPWORDS_PREF_KEY), DEFAULT_STOPWORDS_PREF);`. Cost: 4 extra lines and a temporary variable that holds `null` for a moment.

3. **Lines 745-746 and 755-756, 769-770: two cache fields that only make sense together.** `cachedStopwordsPref` and `cachedStopWords` are a pair, but each is stored and read on its own, so every use needs the null-check-and-compare. Simpler form: one field, e.g. `private static volatile Map.Entry<String, Set<String>> cache;` or a small `record`, swapped in a single write. Better still, drop the cache. Parsing an 8-word string is trivial next to the regex split that `breakWords` already does on every call. Cost: two fields, a temp copy, a two-part check and two writes, all to save one short `split`.

4. **Lines 760-770: builds a mutable set, then copies it.** The loop fills a `HashSet`, and then `Set.copyOf` copies it into an immutable set. Simpler form: `Arrays.stream(pref.split(",")).map(w -> w.trim().toLowerCase()).filter(w -> !w.isEmpty()).collect(Collectors.toUnmodifiableSet())`. Cost: an extra set is allocated and copied, plus two extra local variables (`stopWords`, `immutable`).

**StandardReconConfigTests.java**

5. **Lines 688-690, 700-702, 712-715: assertions that repeat the one before them.** Each test first checks `assertEquals(Set.of(...), words)`. That already proves exactly which words are in the set, so the `contains` checks that follow add nothing. Simpler form: keep only the `assertEquals`. Cost: 10 lines that add no coverage.

6. **Lines 695 and 707: a stub created just to call a static method.** `breakWords` is static, so `new StandardReconConfigStub()` isn't needed. The first test (line 686) already calls `StandardReconConfig.breakWords(...)` directly. Simpler form: do the same in all three tests. Cost: two pointless objects, and calling a static method through an instance misleads the reader and triggers compiler warnings.

7. **Lines 682-716: three copies of the same test.** Each test sets the preference, calls `breakWords`, and checks the result; only the inputs differ. Simpler form: one `@Test(dataProvider = ...)` that takes (pref, input, expected) as rows. Cost: about 30 lines of repeated test code, and every new case means another copy.
