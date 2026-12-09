# /simplify evaluation: bcc2499e39

**Commit:** bcc2499e39 Fix scatterplot facet. Fixes #4926 (#7668)  
**Author:** Tom Morris, 2026-10-10  
**Claude Code:** 2.1.337, model claude-opus-5-5, effort high  
**Status:** done

## Verdict

preserved

## Checks

| Check | Before (original commit) | After (/simplify) |
|---|---|---|
| Lint | pass | pass |
| Unit tests | 41 run, 0 failed, 0 errors | 41 run, 0 failed, 0 errors |
| Smoke test | 17 passed, 0 failed | 17 passed, 0 failed |

Test filter: `com/google/refine/commands/browsing/*Test*.java,com/google/refine/browsing/facets/*Test*.java` in modules `main,modules/core`

## What /simplify changed

```
 .../commands/browsing/GetScatterplotCommand.java    |  8 +++++---
 .../grid/column/facet/scatterplot-facet.cy.js       | 17 +++++------------
 .../facets/ScatterplotDrawingRowVisitor.java        |  9 +++++----
 .../refine/browsing/facets/ScatterplotFacet.java    | 21 +++++++++------------
 4 files changed, 24 insertions(+), 31 deletions(-)
```

Saved as branch `simplify/bcc2499e39` (parent: the original commit). See the change with `git diff bcc2499e39 simplify/bcc2499e39`, or check it out with `git checkout simplify/bcc2499e39`.

- Lines: +24 / -31 (net -7)
- Methods removed (1): ScatterplotDrawingRowVisitor.java: ScatterplotDrawingRowVisitor(int,int,double,double,double,double,int,ScatterplotFacet.LinLog,ScatterplotFacet.LinLog,ScatterplotFacet.Rotation,double,Color) [constructor]
- Methods added (1): ScatterplotDrawingRowVisitor.java: ScatterplotDrawingRowVisitor(int,int,double,double,double,double,int,LinLog,LinLog,Rotation,double,Color) [constructor]
- Superclass changes: none
- Test files edited: main/tests/cypress/cypress/e2e/project/grid/column/facet/scatterplot-facet.cy.js

_Method and class counts come from a regex scan of the Java source, so treat them as approximate._

Full diff: `simplify.diff`

## RefactoringMiner

### Upstream commit (what the developer did): 33 refactoring(s)

- **Try With Resources**: Try With Resources try(ServletOutputStream sos=response.getOutputStream()) in method public doGet(request HttpServletRequest, response HttpServletResponse) : void from class com.google.refine.commands.browsing.GetScatterplotCommand (GetScatterplotCommand.java:91 -> GetScatterplotCommand.java:88)
- **Change Attribute Type**: Change Attribute Type dim_x : int to dim_x : ScatterplotFacet.LinLog in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:112 -> GetScatterplotCommand.java:105)
- **Add Attribute Annotation**: Add Attribute Annotation @JsonProperty(ScatterplotFacet.DIM_X) in attribute public dim_x : ScatterplotFacet.LinLog from class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:112 -> GetScatterplotCommand.java:104)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonIgnore in attribute public dim_x : int from class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:111 -> GetScatterplotCommand.java:105)
- **Change Attribute Type**: Change Attribute Type dim_y : int to dim_y : ScatterplotFacet.LinLog in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:114 -> GetScatterplotCommand.java:107)
- **Add Attribute Annotation**: Add Attribute Annotation @JsonProperty(ScatterplotFacet.DIM_Y) in attribute public dim_y : ScatterplotFacet.LinLog from class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:114 -> GetScatterplotCommand.java:106)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonIgnore in attribute public dim_y : int from class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:113 -> GetScatterplotCommand.java:107)
- **Change Attribute Type**: Change Attribute Type rotation : int to rotation : ScatterplotFacet.Rotation in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:116 -> GetScatterplotCommand.java:109)
- **Change Attribute Type**: Change Attribute Type dim_x : int to dim_x : ScatterplotFacet.LinLog in class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:57 -> ScatterplotDrawingRowVisitor.java:57)
- **Change Attribute Type**: Change Attribute Type dim_y : int to dim_y : ScatterplotFacet.LinLog in class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:58 -> ScatterplotDrawingRowVisitor.java:58)
- **Change Parameter Type**: Change Parameter Type dim_x : int to dim_x : ScatterplotFacet.LinLog in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x ScatterplotFacet.LinLog, dim_y ScatterplotFacet.LinLog, rotation ScatterplotFacet.Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:75)
- **Change Parameter Type**: Change Parameter Type dim_y : int to dim_y : ScatterplotFacet.LinLog in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x ScatterplotFacet.LinLog, dim_y ScatterplotFacet.LinLog, rotation ScatterplotFacet.Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:75)
- **Change Parameter Type**: Change Parameter Type rotation : int to rotation : ScatterplotFacet.Rotation in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x ScatterplotFacet.LinLog, dim_y ScatterplotFacet.LinLog, rotation ScatterplotFacet.Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:75)
- **Change Return Type**: Change Return Type int to LinLog in method public getDimX() : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:338 -> ScatterplotFacet.java:344)
- **Change Return Type**: Change Return Type int to LinLog in method public getDimY() : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:343 -> ScatterplotFacet.java:349)
- **Modify Method Annotation**: Modify Method Annotation @JsonProperty(DIM_Y) to @JsonProperty(value = DIM_Y) in method public getDimY() : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:342 -> ScatterplotFacet.java:348)
- **Change Return Type**: Change Return Type double to Rotation in method public getRotation() : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:353 -> ScatterplotFacet.java:360)
- **Add Method Annotation**: Add Method Annotation @JsonInclude(Include.NON_NULL) in method public getRotation() : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:352 -> ScatterplotFacet.java:359)
- **Modify Method Annotation**: Modify Method Annotation @JsonProperty(ROTATION) to @JsonProperty(value = ROTATION) in method public getRotation() : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:352 -> ScatterplotFacet.java:358)
- **Change Parameter Type**: Change Parameter Type rotation : int to rotation : Rotation in method public createRotationMatrix(rotation Rotation, l double) : AffineTransform from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:606 -> ScatterplotFacet.java:609)
- **Change Parameter Type**: Change Parameter Type dim_x : int to dim_x : LinLog in method public translateCoordinates(p Point2D.Double, min_x double, max_x double, min_y double, max_y double, dim_x LinLog, dim_y LinLog, l double, t AffineTransform) : Point2D.Double from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:625 -> ScatterplotFacet.java:628)
- **Change Parameter Type**: Change Parameter Type dim_y : int to dim_y : LinLog in method public translateCoordinates(p Point2D.Double, min_x double, max_x double, min_y double, max_y double, dim_x LinLog, dim_y LinLog, l double, t AffineTransform) : Point2D.Double from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:625 -> ScatterplotFacet.java:628)
- **Change Attribute Type**: Change Attribute Type dim_x : int to dim_x : LinLog in class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:105 -> ScatterplotFacet.java:133)
- **Add Attribute Annotation**: Add Attribute Annotation @JsonProperty(DIM_X) in attribute protected dim_x : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:105 -> ScatterplotFacet.java:132)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonIgnore in attribute protected dim_x : int from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:104 -> ScatterplotFacet.java:133)
- **Change Attribute Type**: Change Attribute Type dim_y : int to dim_y : LinLog in class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:107 -> ScatterplotFacet.java:135)
- **Add Attribute Annotation**: Add Attribute Annotation @JsonProperty(DIM_Y) in attribute protected dim_y : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:107 -> ScatterplotFacet.java:134)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonIgnore in attribute protected dim_y : int from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:106 -> ScatterplotFacet.java:135)
- **Change Attribute Type**: Change Attribute Type rotation : int to rotation : Rotation in class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:111 -> ScatterplotFacet.java:138)
- **Add Attribute Annotation**: Add Attribute Annotation @JsonProperty(value = ROTATION) in attribute protected rotation : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:111 -> ScatterplotFacet.java:137)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonIgnore in attribute protected rotation : int from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:110 -> ScatterplotFacet.java:138)
- **Extract Class**: Extract Class com.google.refine.browsing.facets.ScatterplotFacet.LinLog from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:76 -> ScatterplotFacet.java:77)
- **Extract Class**: Extract Class com.google.refine.browsing.facets.ScatterplotFacet.Rotation from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:76 -> ScatterplotFacet.java:77)

### /simplify output: 14 refactoring(s)

- **Change Attribute Type**: Change Attribute Type dim_x : ScatterplotFacet.LinLog to dim_x : LinLog in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:105 -> GetScatterplotCommand.java:107)
- **Change Attribute Type**: Change Attribute Type dim_y : ScatterplotFacet.LinLog to dim_y : LinLog in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:107 -> GetScatterplotCommand.java:109)
- **Change Attribute Type**: Change Attribute Type rotation : ScatterplotFacet.Rotation to rotation : Rotation in class com.google.refine.commands.browsing.GetScatterplotCommand.PlotterConfig (GetScatterplotCommand.java:109 -> GetScatterplotCommand.java:111)
- **Change Attribute Type**: Change Attribute Type dim_x : ScatterplotFacet.LinLog to dim_x : LinLog in class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:57 -> ScatterplotDrawingRowVisitor.java:59)
- **Change Attribute Type**: Change Attribute Type dim_y : ScatterplotFacet.LinLog to dim_y : LinLog in class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:58 -> ScatterplotDrawingRowVisitor.java:60)
- **Change Parameter Type**: Change Parameter Type dim_x : ScatterplotFacet.LinLog to dim_x : LinLog in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x LinLog, dim_y LinLog, rotation Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:77)
- **Change Parameter Type**: Change Parameter Type dim_y : ScatterplotFacet.LinLog to dim_y : LinLog in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x LinLog, dim_y LinLog, rotation Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:77)
- **Change Parameter Type**: Change Parameter Type rotation : ScatterplotFacet.Rotation to rotation : Rotation in method public ScatterplotDrawingRowVisitor(col_x int, col_y int, min_x double, max_x double, min_y double, max_y double, size int, dim_x LinLog, dim_y LinLog, rotation Rotation, dot double, color Color) from class com.google.refine.browsing.facets.ScatterplotDrawingRowVisitor (ScatterplotDrawingRowVisitor.java:75 -> ScatterplotDrawingRowVisitor.java:77)
- **Modify Method Annotation**: Modify Method Annotation @JsonProperty(value = DIM_Y) to @JsonProperty(DIM_Y) in method public getDimY() : LinLog from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:348 -> ScatterplotFacet.java:348)
- **Modify Method Annotation**: Modify Method Annotation @JsonProperty(value = ROTATION) to @JsonProperty(ROTATION) in method public getRotation() : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:358 -> ScatterplotFacet.java:358)
- **Replace Conditional With Ternary**: Replace Conditional With Ternary if(dim == LinLog.LOG) to return dim == LinLog.LOG ? Math.log10(relative + 1) * size / Math.log10(range + 1) : relative * size / range; in method private scale(value double, min double, max double, dim LinLog, size double) : double from class com.google.refine.browsing.facets.ScatterplotFacet (ScatterplotFacet.java:643 -> ScatterplotFacet.java:643)
- **Modify Attribute Annotation**: Modify Attribute Annotation @JsonProperty(value = ROTATION) to @JsonProperty(ROTATION) in attribute protected rotation : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:137 -> ScatterplotFacet.java:137)
- **Modify Method Annotation**: Modify Method Annotation @JsonProperty(value = ROTATION) to @JsonProperty(ROTATION) in method public getRotation() : Rotation from class com.google.refine.browsing.facets.ScatterplotFacet.ScatterplotFacetConfig (ScatterplotFacet.java:140 -> ScatterplotFacet.java:140)
- **Remove Attribute Annotation**: Remove Attribute Annotation @JsonInclude(Include.ALWAYS) in enum constant LIN from class com.google.refine.browsing.facets.ScatterplotFacet.LinLog (ScatterplotFacet.java:81 -> ScatterplotFacet.java:81)

## The Claude run

- Outcome: success, 22 turns, 1.1 min, estimated cost $2.08
- Models: main agent claude-opus-5-5; reviewers claude-opus-5-5; effort high
- MCP servers loaded: none
- Tool calls, main agent: Edit x12, Bash x9, Read x8, Agent x4
- Tool calls, inside reviewers: Read x9, Bash x8
- Permission denials (3): Bash: python3 - <<'EOF'
p='main/tests/cypress/cypress/e2e/project/grid/column/facet/scatterplot-facet.cy.js'
s=open(p).read()
sel="""          from_x: 0.0,
          to_x: 0.5,
          from_y: 0.0,
          to_y: 1.0,
"""
n=s.count(sel); assert n==3, n
s=s.replace(sel,"")
s=s.replace("""        l: 150,
        dot: 1,
        ...facetConfig,""","""        l: 150,
        dot: 1,
        from_x: 0.0,
        to_x: 0.5,
        from_y: 0.0,
        to_y: 1.0,
        ...facetConfig,""",1)
s=s.replace(" * @param {object} facetConfig - Partial scatterplot facet configuration (merged with base config)",
 " * @param {object} facetConfig - Partial scatterplot facet configuration (merged with base config and a fixed selection)")
open(p,'w').write(s)
EOF
git diff main/tests/cypress; Bash: mvn -q -o spotless:check -pl modules/core,main 2>&1 | tail -20; echo "spotless exit: $?"; Bash: mvn -q -o spotless:check -pl modules/core,main

### Reviewers (4)

- **Reuse review** (claude-opus-5-5): [report](claude/subagents/1-reuse-review.md), [transcript](claude/subagents/reuse-review-a7ffdd21bf9965750.jsonl)
- **Simplification review** (claude-opus-5-5): [report](claude/subagents/2-simplification-review.md), [transcript](claude/subagents/simplification-review-a3bd50a0e908232f8.jsonl)
- **Efficiency review** (claude-opus-5-5): [report](claude/subagents/3-efficiency-review.md), [transcript](claude/subagents/efficiency-review-a20d04091f50bf485.jsonl)
- **Altitude review** (claude-opus-5-5): [report](claude/subagents/4-altitude-review.md), [transcript](claude/subagents/altitude-review-a6d2128c431b13268.jsonl)

### Claude's final summary

I made six cleanups across four files. None has been compiled or tested: the request to run Maven formatting/build needed permission, so I couldn't run it. Before committing, run `./refine lint` (CI fails without it) and the `ScatterplotFacetTests` / `ScatterplotDrawCommandTests` test classes. The changes are uncommitted.

**Fixed:**
1. **Duplicate "omit default rotation" rule** (`ScatterplotFacet.java`): `ScatterplotFacet.getRotation()` now returns `config.getRotation()`, so the rule that `NO_ROTATION` isn't written to JSON lives in one place instead of two.
2. **`scale()` helper** (`ScatterplotFacet.java`): it reassigned its own parameter in an if/else; it's now a single conditional return.
3. **Inconsistent annotations** (`ScatterplotFacet.java`): `@JsonProperty(value = X)` is now `@JsonProperty(X)`, matching the rest of the file.
4. **Annotation that did nothing** (`ScatterplotFacet.java`): removed `@JsonInclude(Include.ALWAYS)` from the `LIN` enum constant; it has no effect on an enum constant.
5. **Long qualified names** (`ScatterplotDrawingRowVisitor.java`, `GetScatterplotCommand.java`): imported the nested `LinLog` and `Rotation` types instead of writing `ScatterplotFacet.LinLog` etc. This also brings the visitor's constructor signature, which was over 120 characters, back under the limit.
6. **Repeated test arguments** (`scatterplot-facet.cy.js`): the same `from_x`/`to_x`/`from_y`/`to_y` selection was passed in all three helper calls. It's now in the helper's base config, so each call passes only `dim_x`, `dim_y` and `r`.

**Skipped:**
- **`PlotterConfig` copies `ScatterplotFacetConfig`, and `draw()` copies `initializeFromConfig`:** this was flagged by both the reuse and altitude reviews. Merging them is a larger refactor outside this diff, and the two classes have different defaults (`dot` is 100 in one and 0.5 in the other), so it would change behaviour.
- **`@JsonEnumDefaultValue` does nothing:** it only works if the shared JSON mapper enables reading unknown enum values as the default, and it doesn't. That means unknown values such as the old `"right"`/`"left"` rotations now throw an error, where before they fell back to no rotation. Fixing that is a behaviour decision, so it belongs in `/code-review` rather than this cleanup.
- **Dead `getColor()`:** a false positive; it's still called in two places in `ScatterplotFacet`.
- **Dropping the facet's `dim_x`/`dim_y`/`r` getters, and replacing the null-returning getter with field-level `@JsonInclude(NON_DEFAULT)`:** both would change the JSON output.
- **Turning the four near-identical test JSON blocks into one template:** a small gain that would make the tests harder to read.
- **The new TODO in `GetScatterplotCommand.java`, and the "Default value … if missing" comments:** left as they are, since they record the author's intent.
- **Efficiency:** the diff adds no new cost. Two older issues remain in the per-row path: `log10(range+1)` is recomputed for every row, and a `Point2D` is allocated in each `checkValues` call. They predate this diff, so I left them.

