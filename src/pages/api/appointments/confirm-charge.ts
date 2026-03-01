import type { APIRoute } from 'astro';
import { createSupabaseAdminClient } from '../../../lib/supabase';

export const POST: APIRoute = async ({ request }) => {
  try {
    const { id, fee, payment_method, client_id } = await request.json();
    if (!id) return new Response(JSON.stringify({ error: 'ID de cita requerido' }), { status: 400 });

    const admin = createSupabaseAdminClient();

    // Confirm appointment
    const { error: apptErr } = await admin
      .from('appointments')
      .update({ status: 'confirmada' })
      .eq('id', id);

    if (apptErr) return new Response(JSON.stringify({ error: apptErr.message }), { status: 500 });

    // If there's a fee, create a sale record for the consultation
    if (fee && Number(fee) > 0) {
      const { error: saleErr } = await admin.from('sales').insert({
        client_id: client_id || null,
        total: Number(fee),
        payment_method: payment_method ?? 'efectivo',
        channel: 'presencial',
        status: 'completada',
      });
      if (saleErr) {
        // Appointment was already confirmed, just warn about sale
        return new Response(JSON.stringify({ ok: true, warning: `Cita confirmada pero error al registrar cobro: ${saleErr.message}` }), { status: 200 });
      }
    }

    return new Response(JSON.stringify({ ok: true }), { status: 200 });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: e.message }), { status: 500 });
  }
};
