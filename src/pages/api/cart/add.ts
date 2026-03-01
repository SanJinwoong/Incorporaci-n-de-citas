import type { APIRoute } from 'astro';
import { createSupabaseServerClient, createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request, cookies }) => {
  try {
    const supabase = createSupabaseServerClient(request, cookies);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return new Response(JSON.stringify({ error: 'No autorizado' }), { status: 401 });

    const { product_id, quantity } = await request.json();
    if (!product_id) return new Response(JSON.stringify({ error: 'product_id requerido' }), { status: 400 });

    const admin = createSupabaseAdminClient();

    // Check if item exists already to increment quantity
    const { data: existing } = await admin
      .from('cart_items')
      .select('quantity')
      .eq('client_id', user.id)
      .eq('product_id', product_id)
      .single();

    const newQty = existing ? existing.quantity + (quantity ?? 1) : (quantity ?? 1);

    const { error } = await admin
      .from('cart_items')
      .upsert({ client_id: user.id, product_id, quantity: newQty }, { onConflict: 'client_id,product_id' });

    if (error) return new Response(JSON.stringify({ error: error.message }), { status: 500 });
    return new Response(JSON.stringify({ ok: true }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
