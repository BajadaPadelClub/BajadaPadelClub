// Client-side permission gate (the database enforces the same rules with RLS – see tests/sql_policy_tests.sql)
import test from 'node:test';
import assert from 'node:assert/strict';
import { load } from './extract.mjs';

const P = load([], ['SCORE_ALLOW', 'VIEW_ALLOW', 'ROLE_DENY'], 'var LOCK_ALLOW = {};');
import { fnSource } from './extract.mjs';
const ALLOWED_SRC = fnSource('allowed');
const allowedAs = (r, fn, args) => { const g = new Function('ROLE_DENY', 'SCORE_ALLOW', 'VIEW_ALLOW', 'ME', 'CLUB',
  'function role(){ return ' + JSON.stringify(r) + '; } function clubOn(){ return false; } function clubRole(){ return null; } return (' + ALLOWED_SRC + ');')(P.ROLE_DENY, P.SCORE_ALLOW, P.VIEW_ALLOW, null, null); return g(fn, args); };

test('owner can do everything', () => { for (const a of ['gen', 'delT', 'userDel', 'sc']) assert.equal(allowedAs('owner', a), true, a); });
test('organizer cannot manage users or delete history', () => {
  assert.equal(allowedAs('creator', 'gen'), true);
  for (const a of ['delT', 'delH', 'userAdd', 'userDel', 'ownerSet']) assert.equal(allowedAs('creator', a), false, a);
});
test('scorer and guest can only enter scores', () => {
  for (const r of ['scorer', 'guest']) {
    assert.equal(allowedAs(r, 'sc'), true, r + ' sc');
    for (const a of ['gen', 'delT', 'abs', 'f', 'exportS', 'importS']) assert.equal(allowedAs(r, a), false, r + ' ' + a);
  }
});
test('viewer cannot enter scores', () => {
  assert.equal(allowedAs('viewer', 'sc'), false);
  assert.equal(allowedAs('viewer', 'tab'), true);
});
