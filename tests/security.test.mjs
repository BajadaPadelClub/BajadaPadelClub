// node --test tests/      (Node 18+; no packages needed)
import test from 'node:test';
import assert from 'node:assert/strict';
import { load, HTML } from './extract.mjs';

const V = load(['validEmail', 'validPhone', 'imgFileOk', 'jsonFileOk', 'keyIsSecret', 'safeImg', 'scrubStr', 'scrubDeep', 'csvCell', 'normUrl', 'pinCfg'],
  [], "var IMG_MAX = 10*1024*1024, JSON_MAX = 5*1024*1024, SAFE_IMG_RE = /^data:image\\/(png|jpeg|webp|gif);base64,[A-Za-z0-9+\\/=]+$/; var SITE = null; function siteDB(){ return SITE; } function cfgDB(){ return null; }");

test('email validation', () => {
  for (const ok of ['a.b@x.com', 'mkmoghazy@gmail.com', 'ali+padel@club.co.uk']) assert.ok(V.validEmail(ok), ok);
  for (const bad of ['', 'x', 'a@b', 'a b@x.com', '<script>@x.com', 'a@x.c', 'a@@x.com', 'x'.repeat(250) + '@x.com']) assert.equal(V.validEmail(bad), false, bad);
});
test('phone validation', () => {
  for (const ok of ['01012345678', '+201012345678', '010 1234 5678', '(010)1234-5678']) assert.ok(V.validPhone(ok), ok);
  for (const bad of ['', '1234', 'abcdefghij', '+2010123456789012', '01012345678<']) assert.equal(V.validPhone(bad), false, bad);
});
test('photo upload validation', () => {
  assert.equal(V.imgFileOk({ type: 'image/jpeg', size: 200000 }), '');
  assert.equal(V.imgFileOk({ type: 'image/heic', size: 1 }), '');
  assert.match(V.imgFileOk({ type: 'image/svg+xml', size: 100 }), /photo/);   // SVG can carry script
  assert.match(V.imgFileOk({ type: 'text/html', size: 100 }), /photo/);
  assert.match(V.imgFileOk({ type: 'image/png', size: 11 * 1024 * 1024 }), /too large/);
  assert.match(V.imgFileOk({ type: 'image/png', size: 0 }), /too large/);
  assert.match(V.imgFileOk(null), /No file/);
});
test('backup upload validation', () => {
  assert.equal(V.jsonFileOk({ name: 'padel-x.json', type: '', size: 1000 }), '');
  assert.match(V.jsonFileOk({ name: 'x.exe', type: 'application/x-msdownload', size: 10 }), /json/);
  assert.match(V.jsonFileOk({ name: 'big.json', type: 'application/json', size: 6 * 1024 * 1024 }), /too large/);
});
test('secret keys are refused, anon keys accepted', () => {
  const jwt = role => 'x.' + Buffer.from(JSON.stringify({ role })).toString('base64url') + '.y';
  globalThis.atob = s => Buffer.from(s, 'base64').toString('binary');
  assert.equal(V.keyIsSecret(jwt('anon')), false);
  assert.equal(V.keyIsSecret(jwt('service_role')), true);
  assert.equal(V.keyIsSecret('sb_secret_123'), true);
  assert.equal(V.keyIsSecret('sb_publishable_123'), false);
});
test('XSS: remote data is scrubbed, images and links are whitelisted', () => {
  const d = V.scrubDeep({ n: '<img src=x onerror=alert(1)>', a: ['"`x'], __proto__x: 1 });
  assert.ok(!JSON.stringify(d).match(/[<>`]/));
  assert.equal(V.safeImg('data:image/png;base64,AAAA'), 'data:image/png;base64,AAAA');
  assert.equal(V.safeImg('javascript:alert(1)'), '');
  assert.equal(V.safeImg('data:image/png;base64,AA" onerror="x'), '');
  assert.equal(V.safeImg('data:image/svg+xml;base64,AAAA'), '');
});
test('CSV formula injection is neutralised', () => {
  assert.equal(V.csvCell('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
  assert.equal(V.csvCell('Ali'), '"Ali"');
  assert.equal(V.csvCell('@cmd'), '"\'@cmd"');
});
test('shared links cannot point the app to a foreign database', () => {
  assert.equal(V.pinCfg({ url: 'https://evil.example.com', key: 'k' }), null);
  assert.deepEqual(V.pinCfg({ url: 'https://abc.supabase.co', key: 'k' }), { url: 'https://abc.supabase.co', key: 'k' });
});
test('production build: no debugger, no test mode, no stack traces without ?debug=1', () => {
  assert.ok(/PM_TEST = false/.test(HTML));
  assert.ok(!/\bdebugger\b/.test(HTML));
  assert.ok(!/console\.log\(/.test(HTML));
  assert.ok(/DBG \|\| PM_TEST \? '<pre>'/.test(HTML), 'stack only in debug');
  assert.ok(!/service_role['"]?\s*:\s*['"]ey/.test(HTML), 'no service key in the page');
});
test('HTTPS is enforced', () => {
  assert.match(HTML, /upgrade-insecure-requests/);
  assert.match(HTML, /location\.protocol === 'http:'/);
});
