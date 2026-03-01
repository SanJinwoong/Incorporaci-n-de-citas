import { defineMiddleware } from 'astro:middleware';
import { createSupabaseServerClient, createSupabaseAdminClient } from './lib/supabase';

// Rutas protegidas y sus roles permitidos
const PROTECTED_ROUTES: Record<string, string[]> = {
  '/dashboard/cliente':       ['cliente'],
  '/dashboard/recepcionista': ['recepcionista'],
  '/dashboard/admin':         ['admin'],
};

export const onRequest = defineMiddleware(async (context, next) => {
  const { pathname } = context.url;

  // Verificar si la ruta está protegida
  const allowedRoles = PROTECTED_ROUTES[pathname];
  if (!allowedRoles) {
    return next();
  }

  try {
    const supabase = createSupabaseServerClient(context.request, context.cookies);
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      return context.redirect('/?login=true&error=not-authenticated');
    }

    // Usar admin client para evitar bloqueos de RLS al leer el perfil
    const adminClient = createSupabaseAdminClient();
    const { data: profile } = await adminClient
      .from('profiles')
      .select('role')
      .eq('id', user.id)
      .single();

    if (!profile || !allowedRoles.includes(profile.role)) {
      // Redirigir al dashboard correcto según su rol
      const roleRedirect: Record<string, string> = {
        cliente:       '/dashboard/cliente',
        recepcionista: '/dashboard/recepcionista',
        admin:         '/dashboard/admin',
      };
      const dest = profile ? roleRedirect[profile.role] : '/';
      return context.redirect(dest ?? '/');
    }
  } catch {
    return context.redirect('/');
  }

  return next();
});
