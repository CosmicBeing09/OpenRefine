# Reuse review

Two reuse findings. Nothing in the diff duplicates an existing OpenRefine helper.

1. **`modules/core/src/main/java/com/google/refine/util/JSONUtilities.java`, about lines 146–152 (`getIntElement`)**: the new `i < 0 || i >= a.size()` check repeats what Jackson already does. `ArrayNode.get(int)` returns `null` for a negative or out-of-range index. That's why the original `a.get(i) != null` was already safe for bad indices. Jackson's `ArrayNode.path(i)` goes further: it returns a `MissingNode`, and `MissingNode.asInt(def)` returns `def`. The only real addition is the null-array guard, so the whole method can be `return a == null ? def : a.path(i).asInt(def);`.
   - Cost: about 5 extra lines and a misleading comment. The comment implies the old code could go out of bounds, but it couldn't.

2. **`main/tests/server/src/test/java/com/google/refine/util/JSONUtilitiesTest.java`, lines 21, 30 and 38**: the tests build arrays with `JsonNodeFactory.instance.arrayNode()`. The codebase convention is `ParsingUtilities.mapper.createArrayNode()`, used in about 10 test files (e.g. `main/tests/server/src/com/google/refine/importers/FixedWidthImporterTests.java:84`). This new file is the only one using `JsonNodeFactory`. `ParsingUtilities.mapper.readTree("[10,20]")` would also replace the repeated `add(...)` setup.
   - Cost: a second, inconsistent way to build arrays, though it's minor.

**Test placement (not strictly reuse, but you asked):**
- No `JSONUtilitiesTest` existed before this commit (6d8f0c927); this new file is the only one.
- It's in the wrong place. `JSONUtilities` lives in `modules/core`, and that module's util tests are in `modules/core/src/test/java/com/google/refine/util/` (`ParsingUtilitiesTests.java`, `StringUtilsTests.java`, plus a `TestUtils.java` helper). Those classes use the `*Tests` naming suffix and extend `RefineTest`.
- `main/pom.xml` line 39 sets `testSourceDirectory` to `tests/server/src`, and existing tests sit directly under it (`main/tests/server/src/com/google/refine/...`). The extra `src/test/java/` level in this file's path doesn't match the declared package. I didn't run a build, so I haven't confirmed whether it still compiles or whether the suite in `main/tests/server/conf/tests.xml` picks it up.
- Suggested fix: move it to `modules/core/src/test/java/com/google/refine/util/JSONUtilitiesTests.java` and follow the conventions there.
