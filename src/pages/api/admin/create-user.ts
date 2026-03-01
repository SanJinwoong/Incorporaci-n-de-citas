import type { APIRoute } from 'astro';
import { createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request }) => {
  try {
    const { email, password, full_name, role } = await request.json();
    if (!email || !password || !role) return new Response(JSON.stringify({ error: 'email, password y role son requeridos' }), { status: 400 });

    const admin = createSupabaseAdminClient();

    // Create auth user
    const { data: authData, error: authErr } = await admin.auth.admin.createUser({
      email, password, email_confirm: true,
      user_metadata: { full_name }
    });
    if (authErr) return new Response(JSON.stringify({ error: authErr.message }), { status: 500 });

    const userId = authData.user.id;

    // Upsert profile
    const { error: profileErr } = await admin
      .from('profiles')
      .upsert({ id: userId, email, full_name: full_name ?? '', role });

    if (profileErr) return new Response(JSON.stringify({ error: profileErr.message }), { status: 500 });

    return new Response(JSON.stringify({ ok: true, id: userId }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
