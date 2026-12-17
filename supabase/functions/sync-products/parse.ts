// Pure logic: turns raw sheet rows into validated product rows. No I/O.
export interface CleanRow {
  sku: string;
  name: string;
  cost_price: number; // wholesale
  other_cost: number; // delivery/buffer per unit
  description: string;
  selling_price: number;
  image: string; // validated https URL to download, or ''
  source: string; // stable identity of the image (cell-image key or the URL); '' = no image
}
export interface Skipped { row: number; reason: string }
export interface ParseResult {
  rows: CleanRow[];
  skipped: Skipped[];
  warnings: string[];
  seen: Set<string>; // lower-case SKUs present in the sheet, valid or not
}
export const MAX_ROWS = 1000;

export function toNumber(v: unknown): number | null {
  if (typeof v === 'number') return Number.isFinite(v) ? v : null;
  if (typeof v !== 'string') return null;
  const s = v.replace(/pkr|rs\.?|,|\s/gi, '');
  if (!/^-?\d+(\.\d+)?$/.test(s)) return null;
  return Number(s);
}

/** Returns a safe https image URL, '' for none, or null when invalid. */
export function normalizeImage(raw: unknown): string | null {
  let s = String(raw ?? '').trim();
  if (s === '') return '';
  if (s.length > 2000) return null;
  let u: URL;
  try { u = new URL(s); } catch { return null; }
  if (u.protocol !== 'https:') return null;
  const h = u.hostname.toLowerCase();
  if (h === 'localhost' || h.endsWith('.local') || h.endsWith('.internal') ||
      h.startsWith('[') || /^\d+\.\d+\.\d+\.\d+$/.test(h)) return null;
  if (h === 'drive.google.com') {
    const id = u.pathname.match(/\/file\/d\/([\w-]+)/)?.[1] ?? u.searchParams.get('id');
    if (!id) return null;
    s = `https://drive.google.com/uc?export=view&id=${id}`;
  }
  return s;
}

export function parseRows(raw: unknown[][]): ParseResult {
  const rows: CleanRow[] = [];
  const skipped: Skipped[] = [];
  const warnings: string[] = [];
  const seen = new Set<string>();
  raw.forEach((cells, i) => {
    const row = i + 2; // row 1 is the header
    if (cells.every((c) => String(c ?? '').trim() === '')) return;
    const sku = String(cells[0] ?? '').trim();
    if (sku === '') { skipped.push({ row, reason: 'missing SKU' }); return; }
    if (sku.length > 40) { skipped.push({ row, reason: 'SKU longer than 40 characters' }); return; }
    const key = sku.toLowerCase();
    if (seen.has(key)) { skipped.push({ row, reason: `duplicate SKU ${sku}` }); return; }
    seen.add(key); // present even if the rest of the row is invalid (never deleted for a typo)
    const name = String(cells[1] ?? '').trim();
    if (name === '' || name.length > 120) { skipped.push({ row, reason: 'name missing or over 120 characters' }); return; }
    const cost = toNumber(cells[2]);
    if (cost === null || cost < 0) { skipped.push({ row, reason: 'cost must be a number, 0 or more' }); return; }
    const price = toNumber(cells[3]);
    if (price === null || price <= 0) { skipped.push({ row, reason: 'price must be a number above 0' }); return; }
    const otherRaw = toNumber(cells[6]);
    const other = otherRaw === null || otherRaw < 0 ? 0 : otherRaw;
    const description = String(cells[7] ?? '').trim().slice(0, 1000);
    let image = normalizeImage(cells[4]);
    const imgKey = String(cells[5] ?? '').trim().slice(0, 100);
    if (image === null) { warnings.push(`Row ${row}: image link ignored (needs a normal https link)`); image = ''; }
    rows.push({ sku, name, cost_price: Math.round(cost * 100) / 100, other_cost: Math.round(other * 100) / 100, description, selling_price: Math.round(price * 100) / 100,
      image, source: image && imgKey ? imgKey : image });
  });
  return { rows, skipped, warnings, seen };
}
