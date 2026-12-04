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

function randomCode(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = '';
  for (const value of bytes) binary += String.fromCharCode(value);
  return btoa(binary).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');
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
    return json(401, { error: 'Session ou configuration invalide.' });
  }

  try {
    const payload = await request.json();
    const siteId = String(payload.siteId ?? '');
    const email = String(payload.email ?? '').trim().toLowerCase();
    const role = String(payload.role ?? 'member');
    const roles = [
      'engineer','architect','project_manager','site_supervisor','mason','artisan',
      'contractor','technician','supplier','owner','client','member','laborer',
    ];
    const permissions = [
      'members.manage','members.read','sites.manage','tasks.manage','teams.manage',
      'reports.publish','observations.create','documents.read','documents.manage',
      'finance.read','finance.create','finance.update','finance.approve','chat.read','chat.post',
    ];

    if (!/^[0-9a-f-]{36}$/i.test(siteId) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !roles.includes(role)) {
      return json(400, { error: 'Vérifiez le chantier, l’adresse e-mail et le rôle.' });
    }
    const permissionKeys = Array.isArray(payload.permissionKeys)
      ? payload.permissionKeys.filter((value: unknown) => typeof value === 'string') as string[]
      : [];
    if (permissionKeys.some((permission) => !permissions.includes(permission))) {
      return json(400, { error: 'Une permission demandée est invalide.' });
    }

    const headers = { apikey: publishableKey, Authorization: authorization };
    const userResponse = await fetch(`${url}/auth/v1/user`, { headers });
    if (!userResponse.ok) return json(401, { error: 'Votre session a expiré.' });

    const code = randomCode();
    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();
    const rpcResponse = await fetch(`${url}/rest/v1/rpc/create_site_invitation_v2`, {
      method: 'POST',
      headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        p_site_id: siteId,
        p_invited_email: email,
        p_role_key: role,
        p_token_hash: await sha256Hex(code),
        p_invitation_code: code,
        p_expires_at: expiresAt,
        p_can_view_finances: payload.canViewFinances === true,
        p_can_view_documents: payload.canViewDocuments !== false,
        p_can_post_observations: payload.canPostObservations === true,
        p_permission_keys: permissionKeys,
      }),
    });
    const data = await rpcResponse.json().catch(() => ({}));
    if (!rpcResponse.ok) {
      return json(rpcResponse.status === 403 ? 403 : 400, {
        error: data.message ?? 'L’invitation n’a pas pu être créée.',
      });
    }
    const row = Array.isArray(data) ? data[0] : data;
    return json(201, {
      invitationId: row.invitation_id,
      expiresAt: row.expires_at,
      existingAccount: row.existing_account === true,
      invitationCode: row.existing_account ? null : code,
    });
  } catch {
    return json(400, { error: 'La demande d’invitation est invalide.' });
  }
});
