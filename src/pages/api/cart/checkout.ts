import type { APIRoute } from 'astro';
import { createSupabaseServerClient, createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request, cookies }) => {
  try {
    const supabase = createSupabaseServerClient(request, cookies);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return new Response(JSON.stringify({ error: 'No autorizado' }), { status: 401 });

    const { payment_method } = await request.json();
    const admin = createSupabaseAdminClient();

    // Get cart items with product prices
    const { data: cartItems, error: cartErr } = await admin
      .from('cart_items')
      .select('*, products(id, name, price, stock)')
      .eq('client_id', user.id);

    if (cartErr || !cartItems?.length) return new Response(JSON.stringify({ error: 'Carrito vacío' }), { status: 400 });

    const total = cartItems.reduce((s, i) => s + ((i.products as any).price * i.quantity), 0);

    // Create sale
    const { data: sale, error: saleErr } = await admin
      .from('sales')
      .insert({ client_id: user.id, total, payment_method: payment_method ?? 'efectivo', channel: 'online', status: 'completada' })
      .select()
      .single();

    if (saleErr) return new Response(JSON.stringify({ error: saleErr.message }), { status: 500 });

    // Create sale items
    const saleItems = cartItems.map(i => ({
      sale_id: sale.id,
      product_id: (i.products as any).id,
      quantity: i.quantity,
      unit_price: (i.products as any).price,
      subtotal: (i.products as any).price * i.quantity,
    }));

    await admin.from('sale_items').insert(saleItems);

    // Clear cart
    await admin.from('cart_items').delete().eq('client_id', user.id);

    return new Response(JSON.stringify({ ok: true, sale_id: sale.id }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
