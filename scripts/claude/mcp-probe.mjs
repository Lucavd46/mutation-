// Minimal MCP stdio client: initialize, list tools, optionally call one tool.
import { spawn } from 'node:child_process';
const [cmd, ...rest] = process.argv.slice(2);
const sep = rest.indexOf('--call');
const args = sep >= 0 ? rest.slice(0, sep) : rest;
const call = sep >= 0 ? JSON.parse(rest[sep + 1]) : null;
const p = spawn(cmd, args, { stdio: ['pipe', 'pipe', 'inherit'] });
let buf = ''; const pending = new Map(); let id = 0;
p.stdout.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n')) >= 0) { const line = buf.slice(0, i); buf = buf.slice(i + 1); if (!line.trim()) continue; try { const m = JSON.parse(line); if (pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } } catch {} } });
const rpc = (method, params) => new Promise(r => { const n = ++id; pending.set(n, r); p.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: n, method, params }) + '\n'); });
const t = setTimeout(() => { console.log('TIMEOUT'); p.kill(); process.exit(2); }, 90000);
const init = await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'probe', version: '0' } });
console.log('server:', JSON.stringify(init.result?.serverInfo));
p.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
const tl = await rpc('tools/list', {});
console.log('tools:', tl.result?.tools?.map(x => x.name).join(', '));
if (call) { const r = await rpc('tools/call', call); console.log('call:', JSON.stringify(r).slice(0, 1500)); }
clearTimeout(t); p.kill(); process.exit(0);
