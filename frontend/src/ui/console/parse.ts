export type Parsed =
  | { kind: 'empty' }
  | { kind: 'local'; word: 'help' | 'clear'; topic: string }
  | { kind: 'engine'; name: string; args: Record<string, unknown> }
  | { kind: 'error'; message: string; detail?: Record<string, string> };

const NAME = /^[a-z][a-z0-9_]*(\.[a-z0-9_]+)*$/;
const KEY = /^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*)*$/;

function isObject(v: unknown): v is Record<string, unknown> {
  return !!v && typeof v === 'object' && !Array.isArray(v);
}

export function tokens(line: string): string[] | null {
  const out: string[] = [];
  let cur = '';
  let quote = '';
  let depth = 0;
  let started = false;
  for (let i = 0; i < line.length; i += 1) {
    const c = line[i];
    if (quote) {
      cur += c;
      if (c === '\\' && quote === '"' && i + 1 < line.length) { cur += line[i + 1]; i += 1; continue; }
      if (c === quote) quote = '';
      continue;
    }
    if (c === '"' || c === "'") { quote = c; cur += c; started = true; continue; }
    if (c === '[' || c === '{') depth += 1;
    if (c === ']' || c === '}') depth = Math.max(0, depth - 1);
    if (/\s/.test(c) && depth === 0) {
      if (started) { out.push(cur); cur = ''; started = false; }
      continue;
    }
    cur += c;
    started = true;
  }
  if (quote || depth > 0) return null;
  if (started) out.push(cur);
  return out;
}

export function value(raw: string): unknown {
  if (raw.length >= 2 && raw.startsWith("'") && raw.endsWith("'")) return raw.slice(1, -1);
  try {
    return JSON.parse(raw) as unknown;
  } catch {
    if (raw.length >= 2 && raw.startsWith('"') && raw.endsWith('"')) return raw.slice(1, -1);
    return raw;
  }
}

function put(args: Record<string, unknown>, path: string, v: unknown): boolean {
  const parts = path.split('.');
  let at = args;
  for (const p of parts.slice(0, -1)) {
    const next = at[p];
    if (next === undefined) { const made: Record<string, unknown> = {}; at[p] = made; at = made; continue; }
    if (!isObject(next)) return false;
    at = next;
  }
  at[parts[parts.length - 1]] = v;
  return true;
}

function fromJson(line: string): Parsed {
  let raw: unknown;
  try {
    raw = JSON.parse(line) as unknown;
  } catch (err) {
    return { kind: 'error', message: 'This line is not valid JSON: {reason}', detail: { reason: err instanceof Error ? err.message : String(err) } };
  }
  if (!isObject(raw) || typeof raw.name !== 'string' || !raw.name) return { kind: 'error', message: 'A JSON line names its command, as in {example}', detail: { example: '{"name": "scene.summary", "args": {}}' } };
  const args = raw.args ?? {};
  if (!isObject(args)) return { kind: 'error', message: 'The args of a JSON line are an object' };
  return { kind: 'engine', name: raw.name, args };
}

export function parse(input: string): Parsed {
  const line = input.trim();
  if (!line) return { kind: 'empty' };
  if (line.startsWith('{')) return fromJson(line);
  const head = /^\S+/.exec(line)?.[0] ?? '';
  const rest = line.slice(head.length).trim();
  if (head === 'help' || head === 'clear') return { kind: 'local', word: head, topic: rest };
  if (!NAME.test(head)) return { kind: 'error', message: '{name} is not a command name', detail: { name: head } };
  if (rest.startsWith('{')) {
    let raw: unknown;
    try { raw = JSON.parse(rest) as unknown; } catch (err) {
      return { kind: 'error', message: 'This line is not valid JSON: {reason}', detail: { reason: err instanceof Error ? err.message : String(err) } };
    }
    return isObject(raw) ? { kind: 'engine', name: head, args: raw } : { kind: 'error', message: 'The arguments after the name are not a JSON object' };
  }
  const parts = tokens(rest);
  if (!parts) return { kind: 'error', message: 'A quote or a bracket is not closed' };
  const args: Record<string, unknown> = {};
  for (const part of parts) {
    const eq = part.indexOf('=');
    const key = eq > 0 ? part.slice(0, eq) : '';
    if (!key || !KEY.test(key)) return { kind: 'error', message: 'Write each argument as name=value: {part}', detail: { part } };
    if (!put(args, key, value(part.slice(eq + 1)))) return { kind: 'error', message: '{name} is given twice', detail: { name: key } };
  }
  return { kind: 'engine', name: head, args };
}

export function splitLines(text: string): string[] {
  return text.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
}
