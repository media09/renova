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

function randomToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = '';
  for (const value of bytes) binary += String.fromCharCode(value);
  return btoa(binary).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
}

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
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
    const siteId = String(payload.siteId ?? '');
    const email = String(payload.email ?? '').trim().toLowerCase();
    const role = String(payload.role ?? 'owner');
    if (!/^[0-9a-f-]{36}$/i.test(siteId) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return json(400, { error: 'Indiquez un chantier et une adresse e-mail valides.' });
    }
    if (!['owner', 'client', 'engineer', 'architect', 'project_manager', 'site_supervisor', 'mason', 'artisan', 'contractor', 'technician', 'supplier', 'member'].includes(role)) {
      return json(400, { error: 'Le rôle demandé n’est pas autorisé.' });
    }

    const headers = { apikey: publishableKey, Authorization: authorization };
    const userResponse = await fetch(`${url}/auth/v1/user`, { headers });
    if (!userResponse.ok) return json(401, { error: 'Votre session a expiré. Reconnectez-vous.' });

    const token = randomToken();
    const tokenHash = await sha256Hex(token);
    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
    const rpcResponse = await fetch(`${url}/rest/v1/rpc/create_site_invitation`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        p_site_id: siteId,
        p_invited_email: email,
        p_role_key: role,
        p_token_hash: tokenHash,
        p_expires_at: expiresAt,
        p_can_view_finances: payload.canViewFinances === true,
        p_can_view_documents: payload.canViewDocuments !== false,
        p_can_post_observations: payload.canPostObservations !== false,
      }),
    });
    if (!rpcResponse.ok) {
      const error = await rpcResponse.json().catch(() => ({}));
      if (rpcResponse.status === 403 || error.code === '42501') {
        return json(403, { error: 'Vous ne pouvez pas inviter de membre sur ce chantier.' });
      }
      return json(400, { error: 'L’invitation n’a pas pu être créée. Vérifiez le chantier et réessayez.' });
    }

    const baseUrl = Deno.env.get('RENOVA_INVITATION_URL') ?? 'renova://site-invitation';
    const invitationUrl = `${baseUrl}${baseUrl.includes('?') ? '&' : '?'}token=${encodeURIComponent(token)}`;
    return json(201, { invitationUrl, expiresAt });
  } catch {
    return json(400, { error: 'La demande est invalide. Vérifiez les informations saisies.' });
  }
});
