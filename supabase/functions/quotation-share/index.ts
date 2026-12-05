import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

function html(value: unknown): string {
  return String(value ?? "").replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[c] ?? c);
}

function tokenValue(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = "";
  for (const value of bytes) binary += String.fromCharCode(value);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

async function hash(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(supabaseUrl, serviceKey, {
  auth: { autoRefreshToken: false, persistSession: false },
});

async function createShare(req: Request, body: Record<string, unknown>): Promise<Response> {
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return json(401, { error: "Session requise." });
  const token = authorization.slice(7);
  const { data: userData, error: userError } = await admin.auth.getUser(token);
  if (userError || !userData.user) return json(401, { error: "Votre session a expiré." });

  const quotationId = String(body.quotationId ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(quotationId)) return json(400, { error: "Devis invalide." });

  const userClient = createClient(supabaseUrl, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: authorization } },
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: quote, error: quoteError } = await userClient
    .from("quotations")
    .select("id,organization_id,client_id,number,status,issue_date,valid_until,currency_code,subtotal,tax_total,discount_total,total,notes,project_title,project_type,project_location,scope_description,estimated_duration_days,payment_terms,exclusions,assumptions,warranty_terms")
    .eq("id", quotationId).single();
  if (quoteError || !quote) return json(404, { error: "Devis introuvable ou accès refusé." });
  const { data: allowed, error: permissionError } = await userClient.rpc("has_organization_permission", {
    p_organization_id: quote.organization_id,
    p_permission: "finance.manage",
  });
  if (permissionError || allowed !== true) return json(403, { error: "Vous ne pouvez pas partager ce devis." });
  if (!["sent", "accepted"].includes(quote.status)) {
    return json(409, { error: "Envoyez d’abord le devis avant de créer son lien de consultation." });
  }

  const [{ data: organization }, { data: client }, { data: lines, error: linesError }] = await Promise.all([
    userClient.from("organizations").select("name,city").eq("id", quote.organization_id).single(),
    userClient.from("clients").select("display_name,address").eq("id", quote.client_id).single(),
    userClient.from("quotation_lines").select("position,description,unit,quantity,unit_price,discount_percent,line_total")
      .eq("quotation_id", quote.id).order("position"),
  ]);
  if (linesError || !organization || !client || !lines?.length) {
    return json(400, { error: "Le devis est incomplet et ne peut pas être partagé." });
  }

  const snapshot = {
    organization: { name: organization.name, city: organization.city },
    client: { name: client.display_name, address: client.address },
    quotation: {
      number: quote.number, issue_date: quote.issue_date, valid_until: quote.valid_until,
      currency_code: quote.currency_code, subtotal: quote.subtotal, tax_total: quote.tax_total,
      discount_total: quote.discount_total, total: quote.total, notes: quote.notes,
      project_title: quote.project_title, project_type: quote.project_type, project_location: quote.project_location,
      scope_description: quote.scope_description, estimated_duration_days: quote.estimated_duration_days,
      payment_terms: quote.payment_terms, exclusions: quote.exclusions, assumptions: quote.assumptions, warranty_terms: quote.warranty_terms,
    },
    lines,
  };
  const rawToken = tokenValue();
  const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString();
  const { error: insertError } = await admin.from("quotation_share_links").insert({
    organization_id: quote.organization_id,
    quotation_id: quote.id,
    token_hash: await hash(rawToken),
    snapshot,
    expires_at: expiresAt,
    created_by: userData.user.id,
  });
  if (insertError) {
    console.error("quotation share insert failed", insertError.message);
    return json(500, { error: "Le lien sécurisé n’a pas pu être créé." });
  }
  const shareUrl = `${supabaseUrl}/functions/v1/quotation-share?token=${encodeURIComponent(rawToken)}`;
  return json(201, { shareUrl, expiresAt });
}

function renderPage(snapshot: Record<string, unknown>, token: string): Response {
  const org = snapshot.organization as Record<string, unknown>;
  const client = snapshot.client as Record<string, unknown>;
  const q = snapshot.quotation as Record<string, unknown>;
  const lines = snapshot.lines as Record<string, unknown>[];
  const currency = html(q.currency_code || "XAF");
  const money = (v: unknown) => Number(v ?? 0).toLocaleString("fr-FR", { maximumFractionDigits: 2 });
  const lineRows = lines.map((line) => `<tr><td>${html(line.description)}</td><td>${html(line.quantity)} ${html(line.unit)}</td><td>${money(line.unit_price)} ${currency}</td><td>${money(line.line_total)} ${currency}</td></tr>`).join("");
  const projectTypes: Record<string, string> = {
    building: "Construction neuve", renovation: "Rénovation / réhabilitation",
    architecture: "Études architecturales", engineering: "Études techniques / ingénierie",
    finishing: "Finitions et aménagement", roadworks: "Voirie et terrassement", other: "Autres travaux",
  };
  const details = [
    q.project_title ? `<div class="notes"><strong>Projet : ${html(q.project_title)}</strong><br>${html(projectTypes[String(q.project_type)] || "Travaux BTP")}${q.project_location ? ` · ${html(q.project_location)}` : ""}${q.estimated_duration_days ? ` · Durée estimée : ${html(q.estimated_duration_days)} jours` : ""}</div>` : "",
    q.scope_description ? `<div class="notes"><strong>Périmètre des travaux</strong><br>${html(q.scope_description)}</div>` : "",
    q.payment_terms ? `<div class="notes"><strong>Modalités de paiement</strong><br>${html(q.payment_terms)}</div>` : "",
    q.exclusions ? `<div class="notes"><strong>Prestations non incluses</strong><br>${html(q.exclusions)}</div>` : "",
    q.assumptions ? `<div class="notes"><strong>Hypothèses et réserves techniques</strong><br>${html(q.assumptions)}</div>` : "",
    q.warranty_terms ? `<div class="notes"><strong>Garantie et réception</strong><br>${html(q.warranty_terms)}</div>` : "",
  ].join("");
  const page = `<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex,nofollow"><title>Devis ${html(q.number)} · RENOVA</title>
  <style>
  :root{color-scheme:light;font-family:Inter,system-ui,-apple-system,Segoe UI,sans-serif;background:#f3f5f8;color:#152235}
  *{box-sizing:border-box}body{margin:0}.top{background:linear-gradient(120deg,#071b36,#123b78);color:white;padding:34px 20px}.wrap{max-width:920px;margin:auto}.brand{color:#ffb000;font-weight:900;letter-spacing:3px;font-size:13px}.top h1{font-size:clamp(25px,5vw,38px);margin:14px 0 6px}.top p{color:#d5dfeb;margin:0}.sheet{background:white;margin:-18px auto 40px;padding:clamp(20px,4vw,42px);border-radius:18px;box-shadow:0 18px 60px #17263b14}.meta{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:14px;margin:10px 0 28px}.panel{background:#f6f8fb;border-radius:12px;padding:16px}.muted{color:#64748b;font-size:12px;text-transform:uppercase;letter-spacing:1px;font-weight:700}.panel strong{display:block;margin-top:7px}.tablewrap{overflow:auto}table{width:100%;border-collapse:collapse;min-width:560px}th,td{text-align:left;padding:13px 10px;border-bottom:1px solid #e8edf3;font-size:14px}th{color:#64748b;font-size:11px;text-transform:uppercase}.totals{margin:22px 0 10px auto;max-width:320px}.total{display:flex;justify-content:space-between;padding:8px 0}.grand{border-top:2px solid #e4eaf1;margin-top:8px;padding-top:16px;font-weight:900;font-size:22px;color:#123b78}.notes{background:#fff9e9;border-left:4px solid #ffb000;padding:15px;border-radius:8px;margin-top:25px;white-space:pre-wrap}.actions{border-top:1px solid #e7edf3;margin-top:28px;padding-top:24px}.actions h2{font-size:20px}.fields{display:grid;grid-template-columns:1fr 1fr;gap:12px}input,textarea{width:100%;padding:13px;border:1px solid #d6dee8;border-radius:9px;font:inherit;margin-top:6px}textarea{min-height:90px;grid-column:1/-1}button{border:0;border-radius:9px;padding:13px 18px;font-weight:800;cursor:pointer;margin:10px 8px 0 0}.accept{background:#13835d;color:white}.changes{background:#fff1ce;color:#684600}.reject{background:#fce8e8;color:#9e2929}.status{background:#edf8f3;color:#136848;padding:12px;border-radius:9px}.footer{text-align:center;color:#718096;font-size:12px;padding:20px}@media(max-width:600px){.fields{grid-template-columns:1fr}.sheet{margin-left:10px;margin-right:10px}.top{padding:28px 18px}}
  </style><body><header class="top"><div class="wrap"><div class="brand">RENOVA</div><h1>Proposition de travaux</h1><p>Devis ${html(q.number)} · Préparé par ${html(org.name)}</p></div></header><main class="sheet wrap">
  <div class="meta"><div class="panel"><div class="muted">Professionnel</div><strong>${html(org.name)}</strong><span>${html(org.city || "")}</span></div><div class="panel"><div class="muted">Destinataire</div><strong>${html(client.name)}</strong><span>${html(client.address || "")}</span></div><div class="panel"><div class="muted">Date du devis</div><strong>${html(q.issue_date)}</strong><span>Valable jusqu’au ${html(q.valid_until || "non précisé")}</span></div></div>
  <h2>Détail estimatif des travaux</h2><div class="tablewrap"><table><thead><tr><th>Désignation</th><th>Quantité</th><th>Prix unitaire</th><th>Montant</th></tr></thead><tbody>${lineRows}</tbody></table></div>
  <div class="totals"><div class="total"><span>Sous-total</span><strong>${money(q.subtotal)} ${currency}</strong></div><div class="total"><span>Remises</span><strong>−${money(q.discount_total)} ${currency}</strong></div><div class="total"><span>Taxes</span><strong>${money(q.tax_total)} ${currency}</strong></div><div class="total grand"><span>Total</span><span>${money(q.total)} ${currency}</span></div></div>
  ${details}
  ${q.notes ? `<div class="notes"><strong>Précisions et conditions</strong><br>${html(q.notes)}</div>` : ""}
  <section class="actions"><h2>Votre décision</h2><p>Vous pouvez répondre sans créer de compte RENOVA. Votre réponse sera transmise au professionnel qui vous a envoyé ce devis.</p>
  <div id="result"></div><form id="decision"><div class="fields"><label>Votre nom<input name="name" required maxlength="120" autocomplete="name"></label><label>Votre adresse e-mail (facultatif)<input name="email" type="email" maxlength="254" autocomplete="email"></label><textarea name="message" maxlength="2000" placeholder="Un commentaire ou une précision (facultatif)"></textarea></div>
  <button class="accept" type="submit" data-status="accepted">Accepter le devis</button><button class="changes" type="submit" data-status="changes_requested">Demander une modification</button><button class="reject" type="submit" data-status="rejected">Refuser le devis</button></form><p class="footer">Votre réponse est enregistrée avec votre nom et la date de transmission. Elle constitue une réponse à cette proposition et ne remplace pas une signature électronique qualifiée ou un contrat signé lorsque ceux-ci sont requis.</p></section>
  <div class="footer">Document partagé de manière sécurisée avec RENOVA · Ce retour constitue une réponse enregistrée au devis, et non une signature électronique qualifiée.</div></main>
  <script>
  const form=document.getElementById('decision'),result=document.getElementById('result');
  form.addEventListener('submit',async e=>{e.preventDefault();const button=e.submitter;const data=Object.fromEntries(new FormData(form).entries());data.status=button.dataset.status;button.disabled=true;result.className='status';result.textContent='Transmission de votre réponse…';
  try{const response=await fetch(location.href,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});const payload=await response.json();if(!response.ok)throw new Error(payload.error||'Réponse impossible');form.remove();result.textContent=payload.message||'Votre réponse a été enregistrée. Merci.';}catch(err){result.textContent=err.message;button.disabled=false;}});
  </script></body></html>`;
  return new Response(page, { headers: {
    "Content-Type": "text/html; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Robots-Tag": "noindex, nofollow",
    "Referrer-Policy": "no-referrer",
    "X-Content-Type-Options": "nosniff",
    "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
  } });
}

Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  const url = new URL(request.url);
  const rawToken = url.searchParams.get("token") ?? "";

  if (request.method === "POST" && !rawToken) {
    const authorization = request.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) return json(401, { error: "Session requise." });
    try {
      const body = await request.json();
      const action = String(body.action ?? "");
      if (action !== "list" && action !== "revoke") return await createShare(request, body);
      const { data: userData, error: userError } = await admin.auth.getUser(authorization.slice(7));
      if (userError || !userData.user) return json(401, { error: "Votre session a expiré." });
      const organizationId = String(body.organizationId ?? "");
      if (!/^[0-9a-f-]{36}$/i.test(organizationId)) return json(400, { error: "Organisation invalide." });
      const userClient = createClient(supabaseUrl, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: authorization } },
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { data: allowed, error: permissionError } = await userClient.rpc("has_organization_permission", {
        p_organization_id: organizationId, p_permission: "finance.manage",
      });
      if (permissionError || allowed !== true) return json(403, { error: "Vous ne pouvez pas gérer les liens de cette organisation." });

      if (action === "list") {
        const { data: shares, error: listError } = await admin.from("quotation_share_links")
          .select("id,quotation_id,response_status,respondent_name,response_message,responded_at,expires_at,revoked_at,view_count,created_at,quotations(number)")
          .eq("organization_id", organizationId).order("created_at", { ascending: false }).limit(200);
        if (listError) return json(500, { error: "Les réponses des clients n’ont pas pu être chargées." });
        return json(200, { shares: (shares ?? []).map((share) => ({
          id: share.id, quotationId: share.quotation_id, quotationNumber: (share.quotations as Record<string, unknown> | null)?.number ?? "",
          status: share.response_status, respondentName: share.respondent_name,
          message: share.response_message, respondedAt: share.responded_at,
          expiresAt: share.expires_at, revokedAt: share.revoked_at, viewCount: share.view_count,
          createdAt: share.created_at,
        })) });
      }
      if (action === "revoke") {
        const shareId = String(body.shareId ?? "");
        if (!/^[0-9a-f-]{36}$/i.test(shareId)) return json(400, { error: "Lien invalide." });
        const { data: revoked, error: revokeError } = await admin.from("quotation_share_links")
          .update({ revoked_at: new Date().toISOString() })
          .eq("id", shareId).eq("organization_id", organizationId).is("revoked_at", null)
          .select("id").maybeSingle();
        if (revokeError || !revoked) return json(404, { error: "Ce lien est déjà révoqué ou introuvable." });
        return json(200, { revoked: true });
      }
      return json(400, { error: "Action de gestion inconnue." });
    } catch {
      return json(400, { error: "La demande de gestion est invalide." });
    }
  }
  if (rawToken.length < 40 || rawToken.length > 128) {
    return request.method === "GET"
      ? new Response("Lien de devis invalide.", { status: 404, headers: { "Content-Type": "text/plain; charset=utf-8" } })
      : json(400, { error: "Lien de partage invalide." });
  }
  try {
    const tokenHash = await hash(rawToken);
    const { data: share, error } = await admin.from("quotation_share_links")
      .select("id,organization_id,quotation_id,snapshot,response_status,expires_at,revoked_at,view_count")
      .eq("token_hash", tokenHash).maybeSingle();
    if (error || !share || share.revoked_at || new Date(share.expires_at).getTime() <= Date.now()) {
      return request.method === "GET"
        ? new Response("<!doctype html><meta charset=utf-8><title>Lien indisponible</title><h2>Ce lien de devis n’est plus disponible.</h2><p>Demandez au professionnel de vous transmettre un nouveau lien.</p>", { status: 410, headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "no-referrer", "X-Content-Type-Options": "nosniff", "X-Robots-Tag": "noindex, nofollow" } })
        : json(410, { error: "Ce lien de devis n’est plus disponible." });
    }
    if (request.method === "GET") {
      await admin.from("quotation_share_links").update({
        view_count: Number(share.view_count) + 1, last_viewed_at: new Date().toISOString(),
      }).eq("id", share.id);
      if (share.response_status !== "pending") {
        return new Response("<!doctype html><meta charset=utf-8><title>Réponse enregistrée</title><h2>Une réponse a déjà été enregistrée pour ce devis.</h2><p>Contactez le professionnel si vous souhaitez échanger à nouveau.</p>", { headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" } });
      }
      return renderPage(share.snapshot as Record<string, unknown>, rawToken);
    }
    if (request.method === "POST") {
      const body = await request.json();
      const status = String(body.status ?? "");
      const name = String(body.name ?? "").trim();
      const email = String(body.email ?? "").trim().toLowerCase();
      const message = String(body.message ?? "").trim();
      if (!["accepted", "changes_requested", "rejected"].includes(status) || name.length < 2 || name.length > 120 || email.length > 254 || message.length > 2000) {
        return json(400, { error: "Vérifiez les informations de votre réponse." });
      }
      const { data: recorded, error: responseError } = await admin.rpc("record_public_quotation_response", {
        p_share_id: share.id,
        p_status: status,
        p_name: name,
        p_email: email || null,
        p_message: message || null,
      });
      if (responseError || !recorded) {
        console.error("quotation response rejected", responseError?.message);
        return json(409, { error: "Une réponse a déjà été enregistrée ou le devis n’accepte plus de réponse." });
      }
      const label = status === "accepted" ? "accepté" : status === "rejected" ? "refusé" : "une modification demandée";
      return json(200, { message: `Votre réponse a été enregistrée : devis ${label}. Le professionnel en a été informé.` });
    }
    return json(405, { error: "Méthode non autorisée." });
  } catch (error) {
    console.error("quotation-share request failed", error);
    return json(500, { error: "Le service de partage rencontre un problème. Réessayez plus tard." });
  }
});
