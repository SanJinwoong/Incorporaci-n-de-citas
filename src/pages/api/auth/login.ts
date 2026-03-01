import type { APIRoute } from 'astro';
import { createSupabaseServerClient, createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request, cookies, redirect }) => {
  const formData = await request.formData();
  const email    = formData.get('email')?.toString().trim() ?? '';
  const password = formData.get('password')?.toString() ?? '';

  if (!email || !password) {
    return new Response(
      JSON.stringify({ error: 'Email y contraseña son requeridos.' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    );
  }

  const supabase = createSupabaseServerClient(request, cookies);
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });

  if (error || !data.user) {
    return new Response(
      JSON.stringify({ error: 'Credenciales incorrectas. Verifica tu email y contraseña.' }),
      { status: 401, headers: { 'Content-Type': 'application/json' } }
    );
  }

  // Obtener el rol del usuario usando el cliente admin (omite RLS)
  const adminClient = createSupabaseAdminClient();
  const { data: profile, error: profileError } = await adminClient
    .from('profiles')
    .select('role, full_name, is_active')
    .eq('id', data.user.id)
    .single();

  if (profileError || !profile) {
    await supabase.auth.signOut();
    return new Response(
      JSON.stringify({ error: 'No se encontró el perfil del usuario.' }),
      { status: 404, headers: { 'Content-Type': 'application/json' } }
    );
  }

  if (!profile.is_active) {
    await supabase.auth.signOut();
    return new Response(
      JSON.stringify({ error: 'Tu cuenta está desactivada. Contacta al administrador.' }),
      { status: 403, headers: { 'Content-Type': 'application/json' } }
    );
  }

  // Redirigir según rol
  const roleRoutes: Record<string, string> = {
    cliente:       '/dashboard/cliente',
    recepcionista: '/dashboard/recepcionista',
    admin:         '/dashboard/admin',
  };

  const destination = roleRoutes[profile.role] ?? '/';

  return new Response(
    JSON.stringify({
      ok:   true,
      role: profile.role,
      name: profile.full_name,
      redirect: destination,
    }),
    { status: 200, headers: { 'Content-Type': 'application/json' } }
  );
};
