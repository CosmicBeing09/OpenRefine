import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

/** Differential test + rough benchmark: original vs /simplify DoubleBackslashFilterWriter. */
public class Harness3 {

    // ---- the two implementations, extracted verbatim from CsvExporter.java ----
    static class OrigFilter extends FilterWriter {

        private boolean pendingBackslash = false;

        OrigFilter(Writer out) {
            super(out);
        }

        @Override
        public void write(int c) throws IOException {
            writeChar((char) c);
        }

        @Override
        public void write(char[] cbuf, int off, int len) throws IOException {
            for (int i = off; i < off + len; i++) {
                writeChar(cbuf[i]);
            }
        }

        @Override
        public void write(String str, int off, int len) throws IOException {
            for (int i = off; i < off + len; i++) {
                writeChar(str.charAt(i));
            }
        }

        @Override
        public void flush() throws IOException {
            flushPendingBackslash();
            super.flush();
        }

        @Override
        public void close() throws IOException {
            flushPendingBackslash();
            super.close();
        }

        private void writeChar(char c) throws IOException {
            if (c == '\\') {
                if (pendingBackslash) {
                    out.write('\\');
                    pendingBackslash = false;
                } else {
                    pendingBackslash = true;
                }
            } else {
                flushPendingBackslash();
                out.write(c);
            }
        }

        private void flushPendingBackslash() throws IOException {
            if (pendingBackslash) {
                out.write('\\');
                pendingBackslash = false;
            }
        }
    }
    static class SimpFilter extends FilterWriter {

        private boolean pendingBackslash = false;

        SimpFilter(Writer out) {
            super(out);
        }

        @Override
        public void write(int c) throws IOException {
            writeChar((char) c);
        }

        @Override
        public void write(char[] cbuf, int off, int len) throws IOException {
            int end = off + len;
            int runStart = -1;
            for (int i = off; i < end; i++) {
                if (cbuf[i] == '\\') {
                    if (runStart >= 0) {
                        flushPendingBackslash();
                        out.write(cbuf, runStart, i - runStart);
                        runStart = -1;
                    }
                    if (pendingBackslash) {
                        out.write('\\');
                        pendingBackslash = false;
                    } else {
                        pendingBackslash = true;
                    }
                } else {
                    if (runStart < 0) {
                        flushPendingBackslash();
                        runStart = i;
                    }
                }
            }
            if (runStart >= 0) {
                out.write(cbuf, runStart, end - runStart);
            }
        }

        @Override
        public void write(String str, int off, int len) throws IOException {
            char[] cbuf = new char[len];
            str.getChars(off, off + len, cbuf, 0);
            write(cbuf, 0, len);
        }

        @Override
        public void flush() throws IOException {
            flushPendingBackslash();
            super.flush();
        }

        @Override
        public void close() throws IOException {
            flushPendingBackslash();
            super.close();
        }

        private void writeChar(char c) throws IOException {
            if (c == '\\') {
                if (pendingBackslash) {
                    out.write('\\');
                    pendingBackslash = false;
                } else {
                    pendingBackslash = true;
                }
            } else {
                flushPendingBackslash();
                out.write(c);
            }
        }

        private void flushPendingBackslash() throws IOException {
            if (pendingBackslash) {
                out.write('\\');
                pendingBackslash = false;
            }
        }
    }
static class Simp2Filter extends Writer {

        private final Writer out;
        private boolean pendingBackslash;

        Simp2Filter(Writer out) {
            this.out = out;
        }

        /**
         * All other write methods of {@link Writer} delegate here. Runs of characters are passed through in bulk; the
         * first backslash of each pair is dropped.
         */
        @Override
        public void write(char[] cbuf, int off, int len) throws IOException {
            int end = off + len;
            int runStart = off;
            for (int i = off; i < end; i++) {
                if (cbuf[i] == '\\') {
                    if (pendingBackslash) {
                        // second of a pair: keep it as part of the current run
                        pendingBackslash = false;
                    } else {
                        out.write(cbuf, runStart, i - runStart);
                        pendingBackslash = true;
                        runStart = i + 1;
                    }
                } else if (pendingBackslash) {
                    // lone backslash, e.g. from an escaped \t, \n, or \r: emit it as-is
                    flushPendingBackslash();
                }
            }
            out.write(cbuf, runStart, end - runStart);
        }

        @Override
        public void flush() throws IOException {
            flushPendingBackslash();
            out.flush();
        }

        @Override
        public void close() throws IOException {
            flushPendingBackslash();
            out.close();
        }

        private void flushPendingBackslash() throws IOException {
            if (pendingBackslash) {
                out.write('\\');
                pendingBackslash = false;
            }
        }
    }

    interface Factory { Writer make(Writer out); }
    static final Factory ORIG = OrigFilter::new, SIMP = Simp2Filter::new, SIMP_OLD = SimpFilter::new;

    /** Feed text through a filter in the given chunks/methods; returns the output (or the exception). */
    static String run(Factory f, String text, int[] cuts, int[] methods, boolean[] flushAfter, boolean close) {
        StringWriter sink = new StringWriter();
        try {
            Writer w = f.make(sink);
            int prev = 0;
            for (int c = 0; c <= cuts.length; c++) {
                int end = c < cuts.length ? cuts[c] : text.length();
                String chunk = text.substring(prev, end);
                switch (methods[c]) {
                    case 0 -> { for (char ch : chunk.toCharArray()) w.write(ch); }              // write(int)
                    case 1 -> { char[] buf = ("@@" + chunk + "##").toCharArray(); w.write(buf, 2, chunk.length()); } // write(char[],off,len)
                    case 2 -> w.write("@@@" + chunk + "#", 3, chunk.length());                   // write(String,off,len)
                    default -> w.write(chunk);                                                    // write(String)
                }
                if (flushAfter[c]) w.flush();
                prev = end;
            }
            if (close) w.close(); else w.flush();
        } catch (Exception e) {
            return "EXCEPTION " + e;
        }
        return sink.toString();
    }

    static String show(String s) { return s.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n").replace("\r", "\\r"); }

    public static void main(String[] a) throws Exception {
        long cases = 0, mismatches = 0, mismatchesOld = 0;
        String firstBad = null;

        // 1) Exhaustive: every string up to length 7 over {\, a, t}, every split point set, every uniform method, flush/close
        char[] alpha = {'\\', 'a', 't'};
        for (int n = 0; n <= 7; n++) {
            int total = (int) Math.pow(3, n);
            for (int code = 0; code < total; code++) {
                StringBuilder sb = new StringBuilder(); int x = code;
                for (int i = 0; i < n; i++) { sb.append(alpha[x % 3]); x /= 3; }
                String s = sb.toString();
                int gaps = Math.max(0, n - 1);
                for (int mask = 0; mask < (1 << gaps); mask++) {
                    List<Integer> cl = new ArrayList<>();
                    for (int g = 0; g < gaps; g++) if ((mask & (1 << g)) != 0) cl.add(g + 1);
                    int[] cuts = cl.stream().mapToInt(Integer::intValue).toArray();
                    for (int m = 0; m < 4; m++) for (int fl = 0; fl < 2; fl++) for (int cl2 = 0; cl2 < 2; cl2++) {
                        int[] methods = new int[cuts.length + 1]; Arrays.fill(methods, m);
                        boolean[] flushes = new boolean[cuts.length + 1]; Arrays.fill(flushes, fl == 1);
                        String o = run(ORIG, s, cuts, methods, flushes, cl2 == 1), p = run(SIMP, s, cuts, methods, flushes, cl2 == 1), q = run(SIMP_OLD, s, cuts, methods, flushes, cl2 == 1); if (!o.equals(q)) { mismatchesOld++; }
                        cases++;
                        if (!o.equals(p)) { mismatches++; if (firstBad == null) firstBad = "in=" + show(s) + " cuts=" + Arrays.toString(cuts) + " method=" + m + " orig=" + show(o) + " simp=" + show(p); }
                    }
                }
            }
        }
        long exhaustive = cases;

        // 2) Random: longer strings, realistic alphabet, mixed methods per chunk, random flushes
        Random r = new Random(7704);
        String alphabet = "\\\\\\\\atnrx\t\n\r é,\"";
        for (int it = 0; it < 2_000_000; it++) {
            int n = r.nextInt(80);
            StringBuilder sb = new StringBuilder(n);
            for (int i = 0; i < n; i++) sb.append(alphabet.charAt(r.nextInt(alphabet.length())));
            String s = sb.toString();
            int k = n == 0 ? 0 : r.nextInt(Math.min(n, 8));
            TreeSet<Integer> cs = new TreeSet<>();
            while (cs.size() < k) cs.add(1 + r.nextInt(Math.max(1, n - 1)));
            int[] cuts = cs.stream().filter(c -> c < n).mapToInt(Integer::intValue).toArray();
            int[] methods = new int[cuts.length + 1]; boolean[] flushes = new boolean[cuts.length + 1];
            for (int i = 0; i < methods.length; i++) { methods[i] = r.nextInt(4); flushes[i] = r.nextInt(5) == 0; }
            boolean close = r.nextBoolean();
            String o = run(ORIG, s, cuts, methods, flushes, close), p = run(SIMP, s, cuts, methods, flushes, close), q = run(SIMP_OLD, s, cuts, methods, flushes, close); if (!o.equals(q)) { mismatchesOld++; }
            cases++;
            if (!o.equals(p)) { mismatches++; if (firstBad == null) firstBad = "in=" + show(s) + " cuts=" + Arrays.toString(cuts) + " methods=" + Arrays.toString(methods) + " orig=" + show(o) + " simp=" + show(p); }
        }
        System.out.printf("DIFFERENTIAL TEST: %,d cases (%,d exhaustive + %,d random)%n  v2.1.337 version vs original: %,d mismatches%n  v2.1.81 version vs original:  %,d mismatches%n", cases, exhaustive, cases - exhaustive, mismatches, mismatchesOld);
        if (firstBad != null) System.out.println("  first mismatch: " + firstBad);

        // 3) Rough throughput: ~40 MB of TSV-like rows, 1 backslash per ~1000 chars
        StringBuilder data = new StringBuilder();
        Random rr = new Random(1);
        while (data.length() < 20_000_000) {
            for (int i = 0; i < 120; i++) data.append(rr.nextInt(1000) == 0 ? '\\' : (char) ('a' + rr.nextInt(26)));
            data.append('\n');
        }
        char[] all = data.toString().toCharArray();
        String[] sinks = {"BufferedWriter(OutputStreamWriter)", "OutputStreamWriter (unbuffered)"};
        int[] chunkSizes = {121, 8192};
        for (String sinkName : sinks) for (int chunk : chunkSizes) {
            double[] best = new double[3];
            for (int which = 0; which < 3; which++) {
                Factory f = which == 0 ? ORIG : which == 1 ? SIMP_OLD : SIMP;
                double bestMs = Double.MAX_VALUE;
                for (int rep = 0; rep < 8; rep++) {
                    OutputStream os = OutputStream.nullOutputStream();
                    Writer base = sinkName.startsWith("Buffered")
                            ? new BufferedWriter(new OutputStreamWriter(os, StandardCharsets.UTF_8), 8192)
                            : new OutputStreamWriter(os, StandardCharsets.UTF_8);
                    Writer w = f.make(base);
                    long t0 = System.nanoTime();
                    for (int off = 0; off < all.length; off += chunk) w.write(all, off, Math.min(chunk, all.length - off));
                    w.flush();
                    double ms = (System.nanoTime() - t0) / 1e6;
                    if (rep >= 3) bestMs = Math.min(bestMs, ms);   // first 3 reps are warm-up
                }
                best[which] = bestMs;
            }
            System.out.printf("THROUGHPUT %-36s chunk=%5d: original %6.1f ms | v2.1.81 %5.1f ms (%.1fx) | v2.1.337 %5.1f ms (%.1fx)%n",
                    sinkName, chunk, best[0], best[1], best[0] / best[1], best[2], best[0] / best[2]);
        }
    }
}
