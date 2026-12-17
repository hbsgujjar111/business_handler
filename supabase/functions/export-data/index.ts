// Edge Function: export-data. Deploy with verify_jwt OFF (it checks x-sync-secret itself).
// Returns all sales, expenses, payouts and partners of SYNC_BUSINESS_ID so the Apps Script can back them up to the sheet.
// Secrets used: SYNC_SECRET, SYNC_BUSINESS_ID (same as sync-products).
import { createClient } from 'npm:@supabase/supabase-js@2';

const MAX_ROWS = 50000;

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });
  const secret = Deno.env.get('SYNC_SECRET') ?? '';
  const given = req.headers.get('x-sync-secret') ?? '';
  if (!secret || !safeEqual(given, secret)) return reply(401, { error: 'Not allowed.' });
  const businessId = Deno.env.get('SYNC_BUSINESS_ID') ?? '';
  if (!/^[0-9a-f-]{36}$/i.test(businessId)) return reply(500, { error: 'SYNC_BUSINESS_ID is not set.' });

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

  async function all(table: string, order: string): Promise<Record<string, unknown>[]> {
    const out: Record<string, unknown>[] = [];
    for (let from = 0; from < MAX_ROWS; from += 1000) {
      const { data, error } = await admin.from(table).select('*').eq('business_id', businessId)
        .order(order, { ascending: true }).order('id', { ascending: true }).range(from, from + 999);
      if (error) throw new Error(`${table}: ${error.message}`);
      out.push(...(data ?? []));
      if (!data || data.length < 1000) break;
    }
    return out;
  }

  try {
    const [sales, expenses, payouts, partners] = await Promise.all([
      all('sales', 'created_at'),
      all('expenses', 'created_at'),
      all('partner_payouts', 'created_at'),
      all('business_members', 'id'),
    ]);
    return reply(200, { exported_at: new Date().toISOString(), sales, expenses, payouts, partners });
  } catch (e) {
    return reply(500, { error: (e as Error).message });
  }
});
