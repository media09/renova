const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json; charset=utf-8' },
  });
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return json(405, { error: 'Méthode non autorisée.' });

  const authorization = request.headers.get('Authorization');
  const url = Deno.env.get('SUPABASE_URL');
  const publishableKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!authorization?.startsWith('Bearer ') || !url || !publishableKey) {
    return json(401, { error: 'Session invalide.' });
  }

  try {
    const payload = await request.json();
    const code = payload.code;
    const isShortCode = typeof code === 'string' && /^[A-HJ-NP-Z2-9]{10}$/i.test(code);
    const isLegacyCode = typeof code === 'string' && /^[A-Za-z0-9_-]{32,64}$/.test(code);
    if (!isShortCode && !isLegacyCode) {
      return json(400, { error: 'Code d’invitation invalide.' });
    }

    const headers = { apikey: publishableKey, Authorization: authorization };
    const userResponse = await fetch(`${url}/auth/v1/user`, { headers });
    if (!userResponse.ok) return json(401, { error: 'Connectez-vous avec l’adresse e-mail invitée.' });

    const response = await fetch(`${url}/rest/v1/rpc/preview_site_invitation`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({ p_token_hash: await sha256Hex(isShortCode ? code.toUpperCase() : code) }),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      return json(400, { error: data.message ?? 'Invitation invalide, expirée ou chantier fermé.' });
    }
    const row = Array.isArray(data) ? data[0] : data;
    return json(200, {
      invitationId: row.invitation_id,
      siteId: row.site_id,
      siteName: row.site_name,
      siteAddress: row.site_address,
      siteCity: row.site_city,
      siteStatus: row.site_status,
      inviterName: row.inviter_name,
      role: row.role_key,
      canViewFinances: row.can_view_finances,
      canViewDocuments: row.can_view_documents,
      canPostObservations: row.can_post_observations,
      permissions: row.permission_keys,
      expiresAt: row.expires_at,
    });
  } catch {
    return json(400, { error: 'Impossible de vérifier ce code.' });
  }
});
