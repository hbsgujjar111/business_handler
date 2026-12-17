// Pure logic: compares sheet rows with database products. No I/O.
import type { CleanRow } from './parse.ts';

export interface DbProduct {
  id: string;
  sku: string | null;
  name: string;
  cost_price: number | string;
  other_cost?: number | string | null;
  description?: string | null;
  selling_price: number | string;
  image_url: string | null;
  image_source_url: string | null;
}
export interface Update { id: string; row: CleanRow; imageChanged: boolean }
export interface Plan {
  inserts: CleanRow[];
  updates: Update[];
  deletes: string[];
  notes: string[];
}
export const MIN_FOR_GUARD = 6;

export function makePlan(existing: DbProduct[], rows: CleanBySku, seen: Set<string>): Plan {
  const notes: string[] = [];
  const bySku = new Map<string, DbProduct>();
  const legacy = new Map<string, DbProduct>(); // empty SKU, keyed by lower-case name
  for (const p of existing) {
    const sku = (p.sku ?? '').trim().toLowerCase();
    if (sku) bySku.set(sku, p);
    else if (!legacy.has(p.name.trim().toLowerCase())) legacy.set(p.name.trim().toLowerCase(), p);
  }
  const inserts: CleanRow[] = [];
  const updates: Update[] = [];
  const matched = new Set<string>();
  for (const r of rows) {
    let p = bySku.get(r.sku.toLowerCase());
    let adopted = false;
    if (!p) {
      const l = legacy.get(r.name.toLowerCase());
      if (l) { p = l; adopted = true; legacy.delete(r.name.toLowerCase()); }
    }
    if (!p) { inserts.push(r); continue; }
    matched.add(p.id);
    const imageChanged = (p.image_source_url ?? '') !== r.source;
    const changed = adopted || p.sku !== r.sku || p.name !== r.name ||
      Number(p.cost_price) !== r.cost_price || Number(p.other_cost ?? 0) !== r.other_cost || (p.description ?? '') !== r.description || Number(p.selling_price) !== r.selling_price || imageChanged;
    if (changed) updates.push({ id: p.id, row: r, imageChanged });
  }
  // Only products that were managed by SKU can be removed; never legacy/empty-SKU ones.
  const managed = existing.filter((p) => (p.sku ?? '').trim() !== '');
  let deletes = managed
    .filter((p) => !matched.has(p.id) && !seen.has((p.sku ?? '').trim().toLowerCase()))
    .map((p) => p.id);
  if (rows.length === 0 && deletes.length > 0) {
    notes.push('No valid rows in the sheet, so nothing was removed.');
    deletes = [];
  } else if (managed.length >= MIN_FOR_GUARD && deletes.length > managed.length / 2) {
    notes.push(`Sheet would remove ${deletes.length} of ${managed.length} toys, so removals were skipped. Check the sheet.`);
    deletes = [];
  }
  return { inserts, updates, deletes, notes };
}
type CleanBySku = CleanRow[];
