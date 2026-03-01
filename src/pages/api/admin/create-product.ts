import type { APIRoute } from 'astro';
import { createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request }) => {
  try {
    const { name, description, price, stock, category, image_url } = await request.json();
    if (!name || price === undefined || stock === undefined) return new Response(JSON.stringify({ error: 'Faltan campos' }), { status: 400 });

    const admin = createSupabaseAdminClient();
    const { data, error } = await admin
      .from('products')
      .insert({ name, description, price, stock, category: category ?? 'general', is_active: true, image_url: image_url || null })
      .select()
      .single();

    if (error) return new Response(JSON.stringify({ error: error.message }), { status: 500 });
    return new Response(JSON.stringify({ data }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
