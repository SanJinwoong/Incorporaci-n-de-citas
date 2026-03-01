import type { APIRoute } from 'astro';
import { createSupabaseServerClient, createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request, cookies }) => {
  try {
    const supabase = createSupabaseServerClient(request, cookies);
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return new Response(JSON.stringify({ error: 'No autorizado' }), { status: 401 });

    const { name, species, breed, birth_date, color, notes, owner_id } = await request.json();
    if (!name || !species) return new Response(JSON.stringify({ error: 'Nombre y especie son requeridos' }), { status: 400 });

    const admin = createSupabaseAdminClient();
    const { data, error } = await admin
      .from('pets')
      .insert({ name, species, breed, birth_date, color, notes, owner_id: owner_id ?? user.id })
      .select()
      .single();

    if (error) return new Response(JSON.stringify({ error: error.message }), { status: 500 });
    return new Response(JSON.stringify({ data }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
