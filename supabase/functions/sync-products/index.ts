// Edge Function: sync-products. Deploy with verify_jwt OFF (this function does its own auth).
// Secrets: SHEET_URL, SYNC_SECRET, SYNC_BUSINESS_ID (SUPABASE_* are provided automatically).
import { createClient } from 'npm:@supabase/supabase-js@2';
import { MAX_ROWS, parseRows } from './parse.ts';
import { makePlan } from './plan.ts';
import type { DbProduct } from './plan.ts';
import type { CleanRow } from './parse.ts';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info, x-sync-secret',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const BUCKET = 'product-images';
const MAX_IMG = 500 * 1024;
const MAX_MIRRORS = 15; // pictures per run; the app and the daily script repeat the sync until none are left
const TIME_BUDGET_MS = 90_000; // stop starting new pictures after this, to stay under the function time limit
const HARD_STOP_MS = 120_000;
const EXT: Record<string, string> = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp' };

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

// Ways to get a small JPEG, tried in order. Google-hosted links may accept a size suffix; the
// free wsrv.nl resizer is the fallback (it downloads the picture itself and returns <= 480 px JPEG).
function variants(src: string): string[] {
  const out: string[] = [];
  const u = new URL(src);
  if (u.hostname.endsWith('googleusercontent.com')) {
    const base = u.pathname.replace(/=[\w-]+$/, '');
    for (const suffix of ['=w480-l75-rj', '=w480']) {
      const v = new URL(src);
      v.pathname = base + suffix;
      out.push(v.toString());
    }
  } else {
    out.push(src);
  }
  out.push(`https://wsrv.nl/?url=${encodeURIComponent(src)}&w=480&h=480&fit=inside&output=jpg&q=75`);
  out.push(`https://wsrv.nl/?url=${encodeURIComponent(src)}&w=320&h=320&fit=inside&output=jpg&q=65`);
  return out;
}

type Mirrored = { url: string } | { err: string };

async function mirror(admin: any, businessId: string, src: string, startedAt: number): Promise<Mirrored> {
  let err = 'unknown';
  for (const candidate of variants(src)) {
    if (Date.now() - startedAt > HARD_STOP_MS) return { err: 'time limit reached' };
    try {
      const res = await fetch(candidate, { signal: AbortSignal.timeout(8000) });
      if (!res.ok) { err = `download failed (HTTP ${res.status})`; continue; }
      const type = (res.headers.get('content-type') ?? '').split(';')[0].trim().toLowerCase();
      const ext = EXT[type];
      if (!ext) { err = `unsupported type ${type || 'unknown'} (need jpg/png/webp)`; continue; }
      const buf = new Uint8Array(await res.arrayBuffer());
      if (buf.byteLength === 0) { err = 'empty image'; continue; }
      if (buf.byteLength > MAX_IMG) { err = `too big (${Math.round(buf.byteLength / 1024)} KB)`; continue; }
      const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(src));
      const hash = [...new Uint8Array(h)].slice(0, 6).map((b) => b.toString(16).padStart(2, '0')).join('');
      const path = `${businessId}/${hash}.${ext}`;
      const up = await admin.storage.from(BUCKET).upload(path, buf, { contentType: type, upsert: true });
      if (up.error) return { err: `upload failed (${up.error.message})` };
      return { url: admin.storage.from(BUCKET).getPublicUrl(path).data.publicUrl };
    } catch (e) {
      err = `error (${(e as Error).message})`;
    }
  }
  return { err };
}

Deno.serve(async (req) => {
  const startedAt = Date.now();
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });

  const url = Deno.env.get('SUPABASE_URL')!;
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const secret = Deno.env.get('SYNC_SECRET') ?? '';
  const sheetUrl = Deno.env.get('SHEET_URL') ?? '';
  if (!secret || !sheetUrl) return reply(500, { error: 'Server is not set up (missing SYNC_SECRET or SHEET_URL).' });

  // ---- auth: shared secret (scheduled) or signed-in business member (button) ----
  let businessId = '';
  let source: 'auto' | 'manual' = 'manual';
  const given = req.headers.get('x-sync-secret');
  if (given !== null) {
    if (!safeEqual(given, secret)) return reply(401, { error: 'Not allowed.' });
    businessId = Deno.env.get('SYNC_BUSINESS_ID') ?? '';
    source = 'auto';
  } else {
    const body = await req.json().catch(() => ({}));
    businessId = String(body?.business_id ?? '');
    const jwt = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
    const { data: u, error: uErr } = await admin.auth.getUser(jwt);
    if (!u?.user) return reply(401, { error: `Please sign in again. (${uErr?.message ?? 'no user'})` });
    // Membership check as the signed-in user, so the same RLS rules as the app apply.
    const asUser = createClient(url, Deno.env.get('SUPABASE_ANON_KEY') ?? '', {
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const { data: b, error: bErr } = await asUser.from('businesses').select('id').eq('id', businessId).limit(1);
    if (bErr) return reply(500, { error: `Membership check failed: ${bErr.message}` });
    if (!b?.length) return reply(403, { error: `Not allowed for this business (${businessId}).` });
  }
  if (!/^[0-9a-f-]{36}$/i.test(businessId)) return reply(400, { error: 'Missing business.' });

  const log = async (r: Record<string, unknown>) => {
    await admin.from('product_sync_runs').insert({ business_id: businessId, source, ...r });
  };
  const fail = async (status: number, message: string) => {
    await log({ ok: false, message });
    return reply(status, { error: message });
  };

  if (source === 'manual') {
    const { data: last } = await admin.from('product_sync_runs').select('ran_at')
      .eq('business_id', businessId).order('ran_at', { ascending: false }).limit(1);
    if (last?.length && Date.now() - new Date(last[0].ran_at).getTime() < 4000) {
      return reply(429, { error: 'A sync just ran. Wait a few seconds and try again.' });
    }
  }

  // ---- 1. read the sheet ----
  let raw: unknown[][];
  try {
    const r = await fetch(`${sheetUrl}${sheetUrl.includes('?') ? '&' : '?'}token=${encodeURIComponent(secret)}`,
      { signal: AbortSignal.timeout(20000) });
    const j = await r.json();
    if (!r.ok || !Array.isArray(j?.rows)) throw new Error(j?.error ?? `status ${r.status}`);
    raw = j.rows;
  } catch (e) {
    return await fail(502, `Could not read the Google Sheet (${(e as Error).message}).`);
  }
  if (raw.length > MAX_ROWS) return await fail(400, `Sheet has more than ${MAX_ROWS} rows.`);

  // ---- 2. validate + plan ----
  const parsed = parseRows(raw);
  const { data: existing, error: exErr } = await admin.from('products')
    .select('id, sku, name, cost_price, other_cost, description, selling_price, image_url, image_source_url')
    .eq('business_id', businessId);
  if (exErr) return await fail(500, `Could not read products (${exErr.message}).`);
  const plan = makePlan((existing ?? []) as DbProduct[], parsed.rows, parsed.seen);

  // ---- 3. images (only new/changed links, capped per run) ----
  let mirrors = 0;
  let deferred = 0; // pictures postponed by the per-run limit or time budget
  const notes = [
    ...parsed.skipped.map((s) => `Row ${s.row} skipped: ${s.reason}`),
    ...parsed.warnings,
    ...plan.notes,
  ];
  const oldUrl = new Map((existing ?? []).map((p: DbProduct) => [p.id, p.image_url ?? '']));
  const oldSrc = new Map((existing ?? []).map((p: DbProduct) => [p.id, p.image_source_url ?? '']));
  const resolveImage = async (r: CleanRow, prevUrl: string, prevSrc: string) => {
    if (r.image === '') return { image_url: '', image_source_url: '' };
    if (r.source === prevSrc) return { image_url: prevUrl, image_source_url: prevSrc };
    if (mirrors >= MAX_MIRRORS || Date.now() - startedAt > TIME_BUDGET_MS) {
      deferred++;
      return { image_url: prevUrl, image_source_url: prevSrc };
    }
    mirrors++;
    const m = await mirror(admin, businessId, r.image, startedAt);
    if ('err' in m) {
      notes.push(`Image for ${r.sku}: ${m.err}`);
      return { image_url: prevUrl, image_source_url: prevSrc };
    }
    return { image_url: m.url, image_source_url: r.source };
  };

  // ---- 4. apply ----
  try {
    const newRows = [];
    for (const r of plan.inserts) {
      newRows.push({ business_id: businessId, sku: r.sku, name: r.name, cost_price: r.cost_price,
        other_cost: r.other_cost, description: r.description, selling_price: r.selling_price, ...(await resolveImage(r, '', '')) });
    }
    for (let i = 0; i < newRows.length; i += 200) {
      const { error } = await admin.from('products').insert(newRows.slice(i, i + 200));
      if (error) throw error;
    }
    const upRows = [];
    for (const u of plan.updates) {
      upRows.push({ id: u.id, business_id: businessId, sku: u.row.sku, name: u.row.name,
        cost_price: u.row.cost_price, other_cost: u.row.other_cost, description: u.row.description, selling_price: u.row.selling_price,
        ...(await resolveImage(u.row, oldUrl.get(u.id) ?? '', oldSrc.get(u.id) ?? '')) });
    }
    for (let i = 0; i < upRows.length; i += 200) {
      const { error } = await admin.from('products').upsert(upRows.slice(i, i + 200), { onConflict: 'id' });
      if (error) throw error;
    }
    for (let i = 0; i < plan.deletes.length; i += 200) {
      const { error } = await admin.from('products').delete()
        .eq('business_id', businessId).in('id', plan.deletes.slice(i, i + 200));
      if (error) throw error;
    }
  } catch (e) {
    return await fail(500, `Sync stopped part-way (${(e as Error).message}). Run it again.`);
  }

  // ---- 5. remove image files no product uses any more (best effort) ----
  try {
    const { data: prods, error: pErr } = await admin.from('products').select('image_url').eq('business_id', businessId);
    const { data: files, error: fErr } = await admin.storage.from(BUCKET).list(businessId, { limit: 1000 });
    if (!pErr && !fErr && prods && files) {
      const used = prods.map((p: { image_url: string | null }) => p.image_url ?? '');
      const orphans = files
        .filter((f: { name: string; id: string | null }) => f.id && !f.name.startsWith('.') &&
          !used.some((u: string) => u.includes(`/${businessId}/${f.name}`)))
        .slice(0, 200)
        .map((f: { name: string }) => `${businessId}/${f.name}`);
      if (orphans.length) {
        const { error } = await admin.storage.from(BUCKET).remove(orphans);
        if (!error) notes.push(`Removed ${orphans.length} unused image file(s) from storage.`);
      }
    }
  } catch { /* cleanup must never fail a sync */ }

  if (deferred > 0) notes.push(`${deferred} picture(s) are still waiting and will load on the next sync.`);

  const result = {
    ok: true,
    images_pending: deferred,
    inserted: plan.inserts.length,
    updated: plan.updates.length,
    deleted: plan.deletes.length,
    skipped: parsed.skipped.length,
    warnings: notes.length - parsed.skipped.length,
    notes: notes.slice(0, 30),
  };
  await log({ ...result, images_pending: undefined, notes: undefined, message: notes.slice(0, 30).join('\n').slice(0, 1500) });
  return reply(200, result);
});
