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
    return json(401, { error: 'Session ou configuration du service invalide.' });
  }

  try {
    const payload = await request.json();
    const headers = { apikey: publishableKey, Authorization: authorization };
    const userResponse = await fetch(`${url}/auth/v1/user`, { headers });
    if (!userResponse.ok) return json(401, { error: 'Connectez-vous avec le compte invité puis réessayez.' });

    let rpc: string;
    let body: Record<string, unknown>;
    // A newly registered account must prove possession of the one-time code.
    // Existing-account inbox invitations are accepted by invitation id.
    const isShortCode = typeof payload.code === 'string' && /^[A-HJ-NP-Z2-9]{10}$/i.test(payload.code);
    const isLegacyCode = typeof payload.code === 'string' && /^[A-Za-z0-9_-]{32,64}$/.test(payload.code);
    if (isShortCode || isLegacyCode) {
      rpc = 'accept_site_invitation';
      body = { p_token_hash: await sha256Hex(isShortCode ? payload.code.toUpperCase() : payload.code) };
    } else if (typeof payload.invitationId === 'string' && /^[0-9a-f-]{36}$/i.test(payload.invitationId)) {
      rpc = 'accept_site_invitation_by_id';
      body = { p_invitation_id: payload.invitationId };
    } else {
      return json(400, { error: 'Indiquez le code reçu ou sélectionnez une invitation de votre compte.' });
    }

    const response = await fetch(`${url}/rest/v1/rpc/${rpc}`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!response.ok) {
      const failure = await response.json().catch(() => ({}));
      const message = typeof failure.message === 'string' ? failure.message : '';
      if (response.status === 403 || failure.code === '42501') {
        return json(403, { error: message || 'Cette invitation est destinée à une autre adresse ou nécessite son code.' });
      }
      if (response.status === 409 || failure.code === '23505') {
        return json(409, { error: 'Votre compte a déjà accès à ce chantier.' });
      }
      return json(400, { error: message || 'Cette invitation est invalide, expirée ou le chantier est fermé.' });
    }
    return json(200, { membership: await response.json() });
  } catch {
    return json(400, { error: 'La demande d’acceptation est invalide.' });
  }
});
