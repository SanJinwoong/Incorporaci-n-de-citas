import type { APIRoute } from 'astro';
import { createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request }) => {
  try {
    const { items, payment_method, client_id } = await request.json();
    if (!items?.length) return new Response(JSON.stringify({ error: 'Sin productos' }), { status: 400 });

    const admin = createSupabaseAdminClient();
    const total = items.reduce((s: number, i: any) => s + i.price * i.qty, 0);

    const { data: sale, error: saleErr } = await admin
      .from('sales')
      .insert({ client_id: client_id || null, total, payment_method: payment_method ?? 'efectivo', channel: 'presencial', status: 'completada' })
      .select()
      .single();

    if (saleErr) return new Response(JSON.stringify({ error: saleErr.message }), { status: 500 });

    const saleItems = items.map((i: any) => ({ sale_id: sale.id, product_id: i.id, quantity: i.qty, unit_price: i.price, subtotal: i.price * i.qty }));
    const { error: itemsErr } = await admin.from('sale_items').insert(saleItems);
    if (itemsErr) return new Response(JSON.stringify({ error: itemsErr.message }), { status: 500 });

    // Decrease stock
    for (const item of items) {
      await admin.rpc('decrement_stock', { product_id: item.id, qty: item.qty }).then(() => {}).catch(() => {});
    }

    return new Response(JSON.stringify({ ok: true, sale_id: sale.id }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
