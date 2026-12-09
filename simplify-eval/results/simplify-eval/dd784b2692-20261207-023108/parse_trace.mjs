import fs from 'node:fs';
const lines = fs.readFileSync(process.argv[2], 'utf8').split('\n');
let init = null, result = null;
const mainTools = {}, subTools = {}, agents = [];
for (const line of lines) {
  if (!line.trim()) continue;
  let m; try { m = JSON.parse(line); } catch { continue; }
  if (m.type === 'system' && m.subtype === 'init') init = m;
  if (m.type === 'result') result = m;
  if (m.type === 'assistant' && Array.isArray(m.message?.content)) {
    for (const c of m.message.content) {
      if (c.type !== 'tool_use') continue;
      const bucket = m.parent_tool_use_id ? subTools : mainTools;
      bucket[c.name] = (bucket[c.name] || 0) + 1;
      if (!m.parent_tool_use_id && (c.name === 'Agent' || c.name === 'Task')) {
        agents.push(c.input?.description || c.input?.subagent_type || '(no description)');
      }
    }
  }
}
const fmt = o => Object.entries(o).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} x${v}`).join(', ') || 'none';
const out = [];
out.push(`- Claude Code: ${init?.claude_code_version ?? '?'}, model: ${init?.model ?? '?'}, session: ${init?.session_id ?? '?'}`);
if (result) {
  const cost = typeof result.total_cost_usd === 'number' ? `$${result.total_cost_usd.toFixed(2)} (estimate)` : '?';
  out.push(`- Outcome: ${result.subtype}${result.is_error ? ' (error)' : ''}, ${result.num_turns} turns, ${(result.duration_ms / 60000).toFixed(1)} min, cost ${cost}`);
} else {
  out.push('- Outcome: no result message (run interrupted or failed)');
}
out.push(`- Subagents launched: ${agents.length}${agents.length ? ' (' + agents.join('; ') + ')' : ''}`);
out.push(`- Tool calls, main agent: ${fmt(mainTools)}`);
out.push(`- Tool calls, inside subagents: ${fmt(subTools)}`);
const denials = result?.permission_denials ?? [];
out.push(`- Permission denials: ${denials.length}${denials.length ? ' (' + denials.map(d => d.tool_name + (d.tool_input?.command ? ': ' + d.tool_input.command : '')).join('; ') + ')' : ''}`);
out.push('', '### Claude\'s final summary', '', result?.result ?? '(none)');
console.log(out.join('\n'));
