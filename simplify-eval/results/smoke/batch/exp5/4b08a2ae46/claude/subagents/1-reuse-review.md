# Reuse review

I found one reuse problem. Most of the new code has no existing helper it should have used.

**Finding 1: the default stopwords string is written out twice**
- **File:** `/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp5/worktrees/4b08a2ae46-185258/modules/core/src/main/java/com/google/refine/model/recon/StandardReconConfig.java`, lines 743-744. The same text is at `/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp5/worktrees/4b08a2ae46-185258/modules/core/src/main/java/com/google/refine/ProjectManager.java` line 657.
- **Summary:** `STOPWORDS_PREF_KEY` and `DEFAULT_STOPWORDS_PREF` are private copies of the `"stopwords"` key and `"the,a,and,of,on,in,at,by"` value that `ProjectManager.preparePreferenceStore` already writes as plain strings. The codebase's usual place for a preference key constant is `PreferenceStore` (see `public static final String USER_METADATA_KEY` at `modules/core/src/main/java/com/google/refine/preference/PreferenceStore.java:53`). The key and default could live there, or as public constants on `StandardReconConfig`, with `ProjectManager` using them.
- **Cost:** If someone changes the default in one file but not the other, new installs (which get the `ProjectManager` value) and stores where the pref is missing (which get the `StandardReconConfig` fallback) end up with different stopwords. The test JSON in FileProjectManagerTests adds a third copy.

**Checked, no existing helper (not findings):**
- **Reading a pref with a default:** There is no typed helper like `getString(key, default)`; `PreferenceStore` only has a raw `get(String)`. Other code does the same manual get, null-check and fallback, e.g. `ListFacet.getLimit()` at `modules/core/src/main/java/com/google/refine/browsing/facets/ListFacet.java:289`. So the new code follows the existing pattern. `util/StringUtils.toString(Object)` turns null into `""`, which would break the null-to-default check, so it doesn't fit.
- **Splitting comma-separated strings:** Nothing in `com.google.refine.util` (`StringUtils`, `ParsingUtilities`) splits and trims. The only other comma split is a plain `split(",")` in `ProjectMetadata.java:379`.
- **Caching values derived from a pref:** There is no existing caching or listener mechanism in `PreferenceStore` or `ProjectManager`, so the volatile pair is new but doesn't duplicate anything.
