const corsHeaders = {'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, x-client-info, apikey, content-type','Access-Control-Allow-Methods':'POST, OPTIONS'};
function json(status:number,body:Record<string,unknown>):Response{return new Response(JSON.stringify(body),{status,headers:{...corsHeaders,'Content-Type':'application/json; charset=utf-8'}});}
// 32-symbol alphabet => 5 bits per character, 50 bits of entropy in 10 characters.
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
function randomCode(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(10));
  return Array.from(bytes, (byte) => CODE_ALPHABET[byte & 31]).join('');
}
async function sha256Hex(v:string):Promise<string>{const d=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(v));return Array.from(new Uint8Array(d),b=>b.toString(16).padStart(2,'0')).join('');}
Deno.serve(async(req:Request):Promise<Response>=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:corsHeaders});
 if(req.method!=='POST')return json(405,{error:'Méthode non autorisée.'});
 const authorization=req.headers.get('Authorization'),url=Deno.env.get('SUPABASE_URL'),key=Deno.env.get('SUPABASE_ANON_KEY');
 if(!authorization?.startsWith('Bearer ')||!url||!key)return json(401,{error:'Session ou configuration invalide.'});
 try{
  const p=await req.json(),siteId=String(p.siteId??''),email=String(p.email??'').trim().toLowerCase(),role=String(p.role??'member');
  const roles=['engineer','architect','project_manager','site_supervisor','mason','artisan','contractor','technician','supplier','owner','client','member','laborer'];
  const perms=['members.manage','members.read','sites.manage','tasks.manage','teams.manage','reports.publish','observations.create','documents.read','documents.manage','finance.read','finance.create','finance.update','finance.approve','chat.read','chat.post'];
  if(!/^[0-9a-f-]{36}$/i.test(siteId)||!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)||!roles.includes(role))return json(400,{error:'Vérifiez le chantier, l’adresse e-mail et le rôle.'});
  const permissionKeys=Array.isArray(p.permissionKeys)?p.permissionKeys.filter((x:unknown)=>typeof x==='string'):[];
  if(permissionKeys.some((x:string)=>!perms.includes(x)))return json(400,{error:'Une permission demandée est invalide.'});
  const headers={apikey:key,Authorization:authorization};
  const auth=await fetch(url+'/auth/v1/user',{headers});if(!auth.ok)return json(401,{error:'Votre session a expiré.'});
  const code=randomCode(),expiresAt=new Date(Date.now()+7*86400000).toISOString();
  const rpc=await fetch(url+'/rest/v1/rpc/create_site_invitation_v2',{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify({
   p_site_id:siteId,p_invited_email:email,p_role_key:role,p_token_hash:await sha256Hex(code),p_invitation_code:code,p_expires_at:expiresAt,
   p_can_view_finances:p.canViewFinances===true,p_can_view_documents:p.canViewDocuments===true,p_can_post_observations:p.canPostObservations===true,p_permission_keys:permissionKeys
  })});
  const data=await rpc.json().catch(()=>({}));
  if(!rpc.ok)return json(rpc.status===403?403:400,{error:data.message??'L’invitation n’a pas pu être créée.'});
  const row=Array.isArray(data)?data[0]:data;
  return json(201,{invitationId:row.invitation_id,expiresAt:row.expires_at,existingAccount:row.existing_account===true,invitationCode:row.existing_account?null:code});
 }catch{return json(400,{error:'La demande d’invitation est invalide.'});}
});