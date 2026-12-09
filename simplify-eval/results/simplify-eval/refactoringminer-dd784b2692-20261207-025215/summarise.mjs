import fs from 'node:fs';
import path from 'node:path';
const [outDir, title] = process.argv.slice(2);
const rows = fs.readFileSync(path.join(outDir, 'analyses.tsv'), 'utf8').trim().split('\n').map(l => l.split('\t'));
const md = [`# RefactoringMiner: ${title}`, ''];
const overview = ['| Analysis | Refactorings | Types |', '|---|---|---|'];
const details = [];
const loc = l => l ? `${l.filePath.split('/').slice(-1)[0]}:${l.startLine}` : '?';
for (const [name, commit, label] of rows) {
  const file = path.join(outDir, `${name}.json`);
  let refs = null;
  try {
    const data = JSON.parse(fs.readFileSync(file, 'utf8'));
    refs = (data.commits || []).flatMap(c => c.refactorings || []);
  } catch { /* missing or unreadable JSON */ }
  if (refs === null) {
    overview.push(`| ${label} | error | see \`${name}.log\` |`);
    details.push(`## ${label}`, '', `Commit \`${commit.slice(0, 10)}\`: RefactoringMiner produced no readable JSON (see \`${name}.log\`).`, '');
    continue;
  }
  const counts = {};
  for (const r of refs) counts[r.type] = (counts[r.type] || 0) + 1;
  const types = Object.entries(counts).sort((a, b) => b[1] - a[1]).map(([t, n]) => `${t} x${n}`).join(', ') || 'none';
  overview.push(`| ${label} | ${refs.length} | ${types} |`);
  details.push(`## ${label}`, '', `Commit \`${commit.slice(0, 10)}\`: ${refs.length} refactoring(s) detected.`, '');
  for (const r of refs) {
    details.push(`- **${r.type}**: ${r.description}`);
    details.push(`  - before: ${loc((r.leftSideLocations || [])[0])}, after: ${loc((r.rightSideLocations || [])[0])}`);
  }
  details.push('');
}
md.push(...overview, '', ...details);
fs.writeFileSync(path.join(outDir, 'summary.md'), md.join('\n') + '\n');
console.log(md.join('\n'));
