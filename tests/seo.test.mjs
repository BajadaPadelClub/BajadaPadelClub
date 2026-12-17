import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { load, HTML, ROOT } from './extract.mjs';

const SITE = 'https://x3padelclub.github.io/x3PadelClub/';
const S = load(['seoFor']);

test('sitemap.xml is valid and lists the canonical https URL', () => {
  const x = readFileSync(join(ROOT, 'sitemap.xml'), 'utf8');
  assert.match(x, /^<\?xml version="1\.0" encoding="UTF-8"\?>/);
  assert.match(x, /<urlset xmlns="http:\/\/www\.sitemaps\.org\/schemas\/sitemap\/0\.9">/);
  const locs = [...x.matchAll(/<loc>([^<]+)<\/loc>/g)].map(m => m[1]);
  assert.deepEqual(locs, [SITE]);
  assert.match(x, /<lastmod>\d{4}-\d{2}-\d{2}<\/lastmod>/);
  assert.ok(!x.includes('#'), 'no hash URLs in the sitemap');
});
test('robots.txt allows the site and points to the sitemap', () => {
  const r = readFileSync(join(ROOT, 'robots.txt'), 'utf8');
  assert.match(r, /^User-agent: \*$/m);
  assert.match(r, /^Allow: \/x3PadelClub\/$/m);
  assert.ok(!/^Disallow: \/\s*$/m.test(r), 'must not block the whole site');
  assert.match(r, new RegExp('^Sitemap: ' + SITE.replace(/\./g, '\\.') + 'sitemap\\.xml$', 'm'));
});
test('head: canonical, robots, og:image, one h1, alt on every static img, JSON-LD', () => {
  assert.match(HTML, new RegExp('<link rel="canonical" href="' + SITE + '">'));
  assert.match(HTML, /<meta name="robots" content="index,follow">/);
  assert.match(HTML, /<meta property="og:image" content="https:\/\/[^"]+icon-512\.png">/);
  assert.equal((HTML.match(/<h1[\s>]/g) || []).length, 1);
  assert.ok(!/<img(?![^>]*\balt=)[^>]*>/.test(HTML), 'every <img> has alt');
  const ld = HTML.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/);
  assert.ok(ld); const j = JSON.parse(ld[1]); assert.equal(j['@context'], 'https://schema.org');
});
test('per-view titles and noindex for private shared views', () => {
  assert.equal(S.seoFor('', {}).robots, 'index,follow');
  assert.equal(S.seoFor('#club=AB12CD34', { club: 'X3' }).robots, 'index,follow');
  assert.match(S.seoFor('#club=AB12CD34', { club: 'X3' }).title, /^X3 · Club page/);
  for (const h of ['#l=abc', '#s=abc', '#j=abc', '#x=abc', '#p=abc', '#ci=AB.e1', '#pp=AB.Ali', '#d=abc'])
    assert.equal(S.seoFor(h, {}).robots, 'noindex,nofollow', h);
  assert.match(S.seoFor('', { tab: 'Board' }).title, /^Board · X3 Padel Club/);
});
