# Efficiency review of diff

Efficiency findings for `bcc2499e3..dd784b269`, all in `/Users/moul7361/Desktop/Refactor2Pattern/eval_projects/OpenRefine/target/smoke/batch/exp6/worktrees/dd784b2692-032711/main/src/com/google/refine/exporters/CsvExporter.java`.

**How the writer is built:** In `ExportRowsCommand.java:135` the writer is either `response.getWriter()` or a bare `new OutputStreamWriter(response.getOutputStream(), encoding)`. Neither is wrapped in a `BufferedWriter`. Both only buffer after the chars have been encoded to bytes, so every `write` call goes through the full lock-and-encode path. Univocity's `TsvWriter` hands over each row as one bulk `write(String, off, len)`. The new filter then splits that row back into single-character calls.

1. **Lines 193-197 and 186-190, `write(String/char[], off, len)` loops through `writeChar`:** a row of N characters becomes N calls to `out.write(int)` instead of one.
   - **Cost:** On the `OutputStreamWriter` path, I believe the JDK's `write(int)` takes a lock, allocates a 1-char array, wraps it in a `CharBuffer` and runs the `CharsetEncoder` once per character. On the Jetty `ResponseWriter` path, I believe each call takes a `synchronized` lock and an error check, and likely a per-char array, before encoding. I did not open the JDK or Jetty source, so those internals come from memory, not this repo. Either way it is O(total exported chars) virtual calls, locks and encoder runs where there used to be O(rows). That is easily 10-100x more overhead per byte for large TSV exports, and it applies even when the data has no backslashes at all.
   - **Cheaper alternative:** In the bulk `write` methods, scan for backslashes with `str.indexOf('\\', i)` or a char loop. Write each run of ordinary characters with one `out.write(str, start, len)` / `out.write(cbuf, start, len)`, and only use the pending-backslash state machine at backslash positions. Add a fast path: if the chunk has no backslash and nothing is pending, do a single `out.write(str, off, len)`.

2. **Lines 214, 221, 227, `writeChar` / `flushPendingBackslash` call `out.write(int)`:** these are the per-character calls to the underlying writer behind finding 1. A run of K normal characters costs K downstream calls instead of 1.
   - **Cheaper alternative:** the same run batching. Or, if you keep the per-char design, wrap `out` in a `BufferedWriter` so each `write(int)` is just an array store and the encoder runs once per buffer. That is the smallest change, but batching is still better.

3. **Line 113, `lineSeparator.contains(String.valueOf(...getEscapeChar()))`:** allocates a one-character String just to check whether it contains a character.
   - **Cost:** about one String allocation per export. Negligible, since it runs once, not per row.
   - **Cheaper alternative:** `lineSeparator.indexOf(tsvSettings.getFormat().getEscapeChar()) >= 0`.

4. **Line 146, `csvWriter.flush()` in `endFile`:** runs once per export, so it adds no real cost. It is also needed to emit a trailing pending backslash. No action needed.

I found no closures capturing large scope and no repeated computation beyond the above. Finding 1 (with finding 2 as its source) is the only one that matters on the hot path.
