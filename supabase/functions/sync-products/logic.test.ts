import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseRows, normalizeImage, toNumber } from './parse.ts';
import { makePlan } from './plan.ts';
import type { DbProduct } from './plan.ts';

const db = (o: Partial<DbProduct>): DbProduct => ({
  id: 'x', sku: 'A1', name: 'Car', cost_price: 100, other_cost: 0, selling_price: 150, image_url: '', image_source_url: '', ...o,
});

test('toNumber', () => {
  assert.equal(toNumber('1,200'), 1200);
  assert.equal(toNumber('PKR 50'), 50);
  assert.equal(toNumber(''), null);
  assert.equal(toNumber('abc'), null);
  assert.equal(toNumber(12.5), 12.5);
});

test('normalizeImage', () => {
  assert.equal(normalizeImage(''), '');
  assert.equal(normalizeImage('http://a.com/x.png'), null);
  assert.equal(normalizeImage('https://127.0.0.1/x.png'), null);
  assert.equal(normalizeImage('https://localhost/x.png'), null);
  assert.equal(normalizeImage('https://a.com/x.png'), 'https://a.com/x.png');
  assert.equal(
    normalizeImage('https://drive.google.com/file/d/AbC_1-2/view?usp=sharing'),
    'https://drive.google.com/uc?export=view&id=AbC_1-2',
  );
});

test('parseRows validation', () => {
  const r = parseRows([
    ['A1', 'Car', 100, 150, ''],
    ['a1', 'Dup', 1, 2, ''],
    ['', 'NoSku', 1, 2, ''],
    ['B2', 'BadPrice', 10, 0, ''],
    ['C3', 'Bike', '1,000', '1,500', 'http://bad'],
    ['', '', '', '', ''],
  ]);
  assert.equal(r.rows.length, 2);
  assert.equal(r.rows[1].cost_price, 1000);
  assert.equal(r.skipped.length, 3);
  assert.equal(r.skipped[0].row, 3);
  assert.equal(r.warnings.length, 1);
  assert.ok(r.seen.has('b2')); // invalid row still counts as present
});

test('plan insert/update/delete', () => {
  const rows = parseRows([['A1', 'Car', 120, 150, ''], ['N1', 'New', 5, 9, '']]).rows;
  const existing = [db({ id: '1' }), db({ id: '2', sku: 'Z9', name: 'Gone' })];
  const p = makePlan(existing, rows, new Set(['a1', 'n1']));
  assert.equal(p.inserts.length, 1);
  assert.deepEqual(p.updates.map((u) => u.id), ['1']);
  assert.deepEqual(p.deletes, ['2']);
});

test('plan: unchanged row makes no update', () => {
  const rows = parseRows([['A1', 'Car', 100, 150, '']]).rows;
  const p = makePlan([db({ id: '1' })], rows, new Set(['a1']));
  assert.equal(p.updates.length, 0);
});

test('plan: legacy empty-SKU product adopted by name, never deleted', () => {
  const rows = parseRows([['A1', 'car', 100, 150, '']]).rows;
  const existing = [db({ id: '1', sku: '', name: 'Car' }), db({ id: '2', sku: '', name: 'Old' })];
  const p = makePlan(existing, rows, new Set(['a1']));
  assert.equal(p.inserts.length, 0);
  assert.equal(p.updates[0].id, '1');
  assert.deepEqual(p.deletes, []);
});

test('plan: invalid row keeps its product', () => {
  const parsed = parseRows([['A1', 'Car', 100, 150, ''], ['B2', '', 1, 1, '']]);
  const p = makePlan([db({ id: '1' }), db({ id: '2', sku: 'B2', name: 'Boat' })], parsed.rows, parsed.seen);
  assert.deepEqual(p.deletes, []);
});

test('plan: empty sheet deletes nothing', () => {
  const p = makePlan([db({ id: '1' })], [], new Set());
  assert.deepEqual(p.deletes, []);
  assert.equal(p.notes.length, 1);
});

test('plan: mass-delete guard', () => {
  const existing = Array.from({ length: 8 }, (_, i) => db({ id: `${i}`, sku: `S${i}`, name: `N${i}` }));
  const parsed = parseRows([['S0', 'N0', 100, 150, '']]);
  const p = makePlan(existing, parsed.rows, parsed.seen);
  assert.deepEqual(p.deletes, []);
  assert.equal(p.notes.length, 1);
});

test('cell image key is the stable source', () => {
  const r = parseRows([['A1', 'Car', 100, 150, 'https://lh3.googleusercontent.com/x=w1000', 'cell:1']]).rows[0];
  assert.equal(r.source, 'cell:1');
  const same = makePlan([db({ id: '1', image_source_url: 'cell:1' })], [r], new Set(['a1']));
  assert.equal(same.updates.length, 0);
  const bumped = parseRows([['A1', 'Car', 100, 150, 'https://lh3.googleusercontent.com/y=w1000', 'cell:2']]).rows;
  assert.equal(makePlan([db({ id: '1', image_source_url: 'cell:1' })], bumped, new Set(['a1'])).updates.length, 1);
});

test('other cost is parsed and compared', () => {
  const r = parseRows([['A1', 'Car', 100, 150, '', '', 50], ['B2', 'Bike', 10, 20, '', '', 'x']]);
  assert.equal(r.rows[0].other_cost, 50);
  assert.equal(r.rows[1].other_cost, 0);
  const p = makePlan([db({ id: '1', other_cost: 0 })], [r.rows[0]], new Set(['a1']));
  assert.equal(p.updates.length, 1);
});

test('description is parsed (max 1000) and compared', () => {
  const long = 'x'.repeat(1500);
  const r = parseRows([['A1', 'Car', 100, 150, '', '', 0, long]]).rows[0];
  assert.equal(r.description.length, 1000);
  const same = makePlan([db({ id: '1', description: r.description })], [r], new Set(['a1']));
  assert.equal(same.updates.length, 0);
  const diff = makePlan([db({ id: '1', description: 'old' })], [r], new Set(['a1']));
  assert.equal(diff.updates.length, 1);
});
