// Pulls single functions / var statements out of index.html so they can be unit-tested without a browser.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
export const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
export const HTML = readFileSync(join(ROOT, 'index.html'), 'utf8');
function matchBlock(src, open) { // index of '{' -> index after matching '}' (skips strings, comments, regex)
  let i = open, depth = 0, prev = '';
  for (; i < src.length; i++) {
    const c = src[i];
    if (c === '"' || c === "'" || c === '`') { const q = c; i++; while (i < src.length && src[i] !== q) { if (src[i] === '\\') i++; i++; } prev = q; continue; }
    if (c === '/' && src[i + 1] === '/') { while (i < src.length && src[i] !== '\n') i++; continue; }
    if (c === '/' && src[i + 1] === '*') { i = src.indexOf('*/', i + 2) + 1; continue; }
    if (c === '/' && (prev === '' || '(,=:[!&|?{};+-*%<>~^'.includes(prev) || /(^|[^\w$])(return|typeof|case|in|of|delete|void|throw|new|else)\s*$/.test(src.slice(Math.max(0, i - 12), i)))) { // regex literal
      i++; let cls = false; while (i < src.length) { const d = src[i]; if (d === '\\') { i += 2; continue; } if (d === '[') cls = true; else if (d === ']') cls = false; else if (d === '/' && !cls) break; i++; }
      while (/[a-z]/i.test(src[i + 1])) i++; prev = '/'; continue; }
    if (c === '{') depth++; else if (c === '}') { depth--; if (depth === 0) return i + 1; }
    if (!/\s/.test(c)) prev = c;
  }
  throw new Error('unbalanced block');
}
export function fnSource(name, src = HTML, last = true) {
  const re = new RegExp('function ' + name + '\\s*\\(', 'g'); let m, at = -1;
  while ((m = re.exec(src))) { at = m.index; if (!last) break; }
  if (at < 0) throw new Error('function not found: ' + name);
  return src.slice(at, matchBlock(src, src.indexOf('{', at)));
}
export function varSource(name, src = HTML) {
  const at = src.indexOf('var ' + name + ' = {'); if (at < 0) throw new Error('var not found: ' + name);
  return src.slice(at, matchBlock(src, src.indexOf('{', at))) + ';';
}
export function load(names, vars = [], prelude = '') {
  const code = prelude + '\n' + vars.map(v => varSource(v)).join('\n') + '\n' + names.map(n => fnSource(n)).join('\n') +
    '\nreturn {' + names.concat(vars).map(n => n + ':' + n).join(',') + '};';
  return new Function(code)();
}
