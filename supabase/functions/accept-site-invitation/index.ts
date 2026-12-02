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
    const { token } = await request.json();
    if (typeof token !== 'string' || !/^[A-Za-z0-9_-]{32,64}$/.test(token)) {
      return json(400, { error: 'Le lien d’invitation est invalide.' });
    }
    const headers = { apikey: publishableKey, Authorization: authorization };
    const userResponse = await fetch(`${url}/auth/v1/user`, { headers });
    if (!userResponse.ok) return json(401, { error: 'Connectez-vous avec le compte invité puis réessayez.' });

    const response = await fetch(`${url}/rest/v1/rpc/accept_site_invitation`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({ p_token_hash: await sha256Hex(token) }),
    });
    if (!response.ok) {
      const failure = await response.json().catch(() => ({}));
      const message = typeof failure.message === 'string' ? failure.message : '';
      if (response.status === 403 || failure.code === '42501') return json(403, { error: 'Cette invitation est destinée à une autre adresse e-mail.' });
      if (response.status === 409 || failure.code === '23505') return json(409, { error: 'Votre compte a déjà accès à ce chantier.' });
      return json(400, { error: message.includes('expirée') ? 'Cette invitation est expirée ou a été annulée.' : 'Cette invitation ne peut pas être acceptée.' });
    }
    return json(200, { membership: await response.json() });
  } catch {
    return json(400, { error: 'La demande d’acceptation est invalide.' });
  }
});
