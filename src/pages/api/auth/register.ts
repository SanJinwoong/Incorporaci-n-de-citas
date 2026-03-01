import type { APIRoute } from 'astro';
import { createSupabaseServerClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request, cookies }) => {
  const formData  = await request.formData();
  const email     = formData.get('email')?.toString().trim() ?? '';
  const password  = formData.get('password')?.toString() ?? '';
  const fullName  = formData.get('full_name')?.toString().trim() ?? '';
  const phone     = formData.get('phone')?.toString().trim() ?? '';
  const confirm   = formData.get('confirm_password')?.toString() ?? '';

  // Validaciones
  if (!email || !password || !fullName) {
    return new Response(
      JSON.stringify({ error: 'Nombre, email y contraseña son obligatorios.' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    );
  }

  if (password !== confirm) {
    return new Response(
      JSON.stringify({ error: 'Las contraseñas no coinciden.' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    );
  }

  if (password.length < 8) {
    return new Response(
      JSON.stringify({ error: 'La contraseña debe tener al menos 8 caracteres.' }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    );
  }

  const supabase = createSupabaseServerClient(request, cookies);

  // Registrar usuario - siempre como 'cliente'
  const { data, error } = await supabase.auth.signUp({
    email,
    password,
    options: {
      data: {
        full_name: fullName,
        phone: phone,
        role: 'cliente', // Forzado, el trigger también lo asigna
      },
    },
  });

  if (error) {
    if (error.message.includes('already registered')) {
      return new Response(
        JSON.stringify({ error: 'Ya existe una cuenta con este email.' }),
        { status: 409, headers: { 'Content-Type': 'application/json' } }
      );
    }
    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 400, headers: { 'Content-Type': 'application/json' } }
    );
  }

  if (!data.user) {
    return new Response(
      JSON.stringify({ error: 'No se pudo crear la cuenta. Intenta de nuevo.' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    );
  }

  // Actualizar el perfil con el teléfono si se proporcionó
  if (phone) {
    await supabase
      .from('profiles')
      .update({ phone })
      .eq('id', data.user.id);
  }

  return new Response(
    JSON.stringify({
      ok: true,
      message: '¡Cuenta creada exitosamente! Bienvenido a la veterinaria.',
      redirect: '/dashboard/cliente',
    }),
    { status: 201, headers: { 'Content-Type': 'application/json' } }
  );
};
