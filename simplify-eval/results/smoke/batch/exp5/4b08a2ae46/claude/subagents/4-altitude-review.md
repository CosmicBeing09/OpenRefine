# Altitude review

I found three altitude problems.

1. **`modules/core/src/main/java/com/google/refine/ProjectManager.java:657`**: The default stopword list is written twice. It is seeded here and repeated as `DEFAULT_STOPWORDS_PREF` at `modules/core/src/main/java/com/google/refine/model/recon/StandardReconConfig.java:744`.
   - **Cost:** The two copies can drift apart. Seeding also writes the value into `workspace.json` on first save. After that the saved value always wins, so a later change to the default never reaches existing users.
   - **Existing pattern:** Other single-value settings like `ui.browsing.listFacet.limit` (`modules/core/src/main/java/com/google/refine/browsing/facets/ListFacet.java:290`) are not seeded. Their default is applied where the value is read. `preparePreferenceStore` only creates the `TopList` containers, which have to exist before anything can be added to them.
   - **Fix:** Drop the `ps.put` and keep the default only where it is read. That also undoes the `FileProjectManagerTests` JSON change.

2. **The same `ps.put` line also affects every project.** `ProjectMetadata.preparePreferenceStore` (`modules/core/src/main/java/com/google/refine/ProjectMetadata.java:149-150`) calls `ProjectManager.preparePreferenceStore`, so every project gets its own copy of `stopwords`.
   - **Cost:** `StandardReconConfig` only reads the workspace-wide store, so these copies are never used. They are still saved in every project's metadata, and they look like a per-project setting that does nothing.

3. **`modules/core/src/main/java/com/google/refine/model/recon/StandardReconConfig.java:745-746`, 757-773**: The new code adds its own cache, held in two static `volatile` fields and keyed on the setting's text.
   - **Cost:** That is extra shared state added to avoid splitting a string of about 8 words. Nothing else in the codebase that reads preferences caches like this.
   - **Fix:** Parse on each call, or hold the parsed set in one immutable field. If more settings need parsing, a typed getter on `PreferenceStore` would be the general fix.
