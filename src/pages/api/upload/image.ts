import type { APIRoute } from 'astro';
import { createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request }) => {
  try {
    const formData = await request.formData();
    const file = formData.get('file') as File | null;
    const type = (formData.get('type') as string) || 'general';

    if (!file || file.size === 0) {
      return new Response(JSON.stringify({ error: 'No se recibió archivo' }), { status: 400 });
    }

    const admin = createSupabaseAdminClient();

    // Create bucket if not exists (public)
    await admin.storage.createBucket('veterinaria', { public: true }).catch(() => {});

    const ext = (file.name.split('.').pop() ?? 'jpg').toLowerCase();
    const filename = `${type}/${Date.now()}-${Math.random().toString(36).slice(2)}.${ext}`;

    const { error: uploadError } = await admin.storage
      .from('veterinaria')
      .upload(filename, Buffer.from(await file.arrayBuffer()), {
        contentType: file.type || 'image/jpeg',
        upsert: true,
      });

    if (uploadError) {
      return new Response(JSON.stringify({ error: uploadError.message }), { status: 500 });
    }

    const { data: { publicUrl } } = admin.storage.from('veterinaria').getPublicUrl(filename);
    return new Response(JSON.stringify({ url: publicUrl }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
