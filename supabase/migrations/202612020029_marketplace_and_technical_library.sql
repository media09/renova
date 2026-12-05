insert into public.organization_role_permissions(role_key,permission_key) values
 ('owner','marketplace.manage'),('admin','marketplace.manage'),
 ('owner','knowledge.manage'),('admin','knowledge.manage')
on conflict do nothing;

create table public.marketplace_listings(
 id uuid primary key default gen_random_uuid(),organization_id uuid not null references public.organizations(id) on delete cascade,
 created_by uuid not null references auth.users(id),title text not null,description text not null,
 category text not null check(category in ('materials','equipment','services','professionals')),
 price numeric(18,2) check(price is null or price>=0),currency_code text not null default 'XAF' check(currency_code ~ '^[A-Z]{3}$'),
 unit text,city text,country_code text,contact_phone text,
 status text not null default 'draft' check(status in ('draft','published','suspended','archived')),
 created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create index marketplace_listings_search_idx on public.marketplace_listings(status,category,created_at desc);
create index marketplace_listings_org_idx on public.marketplace_listings(organization_id,status);
alter table public.marketplace_listings enable row level security;
create policy marketplace_listings_read on public.marketplace_listings for select to authenticated
using(status='published' or public.has_organization_permission(organization_id,'marketplace.manage'));
grant select on public.marketplace_listings to authenticated;
revoke insert,update,delete on public.marketplace_listings from authenticated;

create table public.marketplace_inquiries(
 id uuid primary key default gen_random_uuid(),listing_id uuid not null references public.marketplace_listings(id) on delete cascade,
 seller_organization_id uuid not null references public.organizations(id) on delete cascade,
 buyer_organization_id uuid references public.organizations(id) on delete set null,
 buyer_user_id uuid not null references auth.users(id),message text not null,
 status text not null default 'open' check(status in ('open','responded','closed')),
 response_body text,responded_by uuid references auth.users(id),responded_at timestamptz,
 created_at timestamptz not null default now(),
 check((status='open' and response_body is null and responded_by is null and responded_at is null) or
       (status in ('responded','closed') and response_body is not null and responded_by is not null and responded_at is not null))
);
alter table public.marketplace_inquiries enable row level security;
create policy marketplace_inquiries_read on public.marketplace_inquiries for select to authenticated
using(buyer_user_id=(select auth.uid()) or public.has_organization_permission(seller_organization_id,'marketplace.manage')
 or (buyer_organization_id is not null and public.has_organization_permission(buyer_organization_id,'marketplace.manage')));
grant select on public.marketplace_inquiries to authenticated;
revoke insert,update,delete on public.marketplace_inquiries from authenticated;

create table public.technical_articles(
 id uuid primary key default gen_random_uuid(),organization_id uuid references public.organizations(id) on delete cascade,
 author_id uuid not null references auth.users(id),title text not null,summary text,content text not null,
 category text not null,tags text[] not null default '{}',source_name text,source_url text,
 status text not null default 'draft' check(status in ('draft','published','archived')),
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 check(source_url is null or source_url ~ '^https?://')
);
create index technical_articles_published_idx on public.technical_articles(status,category,created_at desc);
alter table public.technical_articles enable row level security;
create policy technical_articles_read on public.technical_articles for select to authenticated
using(status='published' or author_id=(select auth.uid()) or (organization_id is not null and public.has_organization_permission(organization_id,'knowledge.manage')));
grant select on public.technical_articles to authenticated;
revoke insert,update,delete on public.technical_articles from authenticated;

create table public.technical_article_favorites(
 user_id uuid not null references auth.users(id) on delete cascade,
 article_id uuid not null references public.technical_articles(id) on delete cascade,
 created_at timestamptz not null default now(),primary key(user_id,article_id)
);
alter table public.technical_article_favorites enable row level security;
create policy technical_article_favorites_own on public.technical_article_favorites for all to authenticated
using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
grant select,insert,delete on public.technical_article_favorites to authenticated;

create function public.create_marketplace_listing(
 p_organization_id uuid,p_title text,p_description text,p_category text,p_price numeric default null,
 p_currency_code text default 'XAF',p_unit text default null,p_city text default null,p_country_code text default 'CM',
 p_contact_phone text default null,p_listing_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid;
begin
 if (select auth.uid()) is null or not public.has_organization_permission(p_organization_id,'marketplace.manage') then raise exception 'marketplace_management_forbidden' using errcode='42501'; end if;
 if p_listing_id is null or length(trim(coalesce(p_title,'')))<3 or length(trim(coalesce(p_description,'')))<10 then raise exception 'marketplace_listing_invalid' using errcode='22023'; end if;
 if p_category not in ('materials','equipment','services','professionals') or (p_price is not null and (p_price<0 or p_price in ('NaN'::numeric,'Infinity'::numeric,'-Infinity'::numeric))) then raise exception 'marketplace_listing_price_or_category_invalid' using errcode='22023'; end if;
 insert into public.marketplace_listings(id,organization_id,created_by,title,description,category,price,currency_code,unit,city,country_code,contact_phone)
 values(p_listing_id,p_organization_id,(select auth.uid()),trim(p_title),trim(p_description),p_category,p_price,coalesce(p_currency_code,'XAF'),p_unit,p_city,upper(coalesce(p_country_code,'CM')),p_contact_phone)
 returning id into v_id;
 return v_id;
end $$;

create function public.set_marketplace_listing_status(p_listing_id uuid,p_status text) returns void
language plpgsql security definer set search_path=''
as $$
declare v_listing public.marketplace_listings%rowtype;
begin
 select * into v_listing from public.marketplace_listings where id=p_listing_id for update;
 if not found or not public.has_organization_permission(v_listing.organization_id,'marketplace.manage') then raise exception 'marketplace_listing_forbidden' using errcode='42501'; end if;
 if p_status not in ('draft','published','suspended','archived') then raise exception 'marketplace_status_invalid' using errcode='22023'; end if;
 update public.marketplace_listings set status=p_status,updated_at=now() where id=p_listing_id;
end $$;

create function public.create_marketplace_inquiry(p_listing_id uuid,p_message text,p_buyer_organization_id uuid default null,p_inquiry_id uuid default gen_random_uuid())
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_listing public.marketplace_listings%rowtype;v_id uuid;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select * into v_listing from public.marketplace_listings where id=p_listing_id and status='published';
 if not found then raise exception 'marketplace_listing_unavailable' using errcode='P0002'; end if;
 if v_listing.created_by=(select auth.uid()) then raise exception 'cannot_inquire_on_own_listing' using errcode='42501'; end if;
 if p_buyer_organization_id is not null and not public.is_organization_member(p_buyer_organization_id) then raise exception 'buyer_organization_forbidden' using errcode='42501'; end if;
 if length(trim(coalesce(p_message,'')))<5 then raise exception 'marketplace_inquiry_message_required' using errcode='22023'; end if;
 insert into public.marketplace_inquiries(id,listing_id,seller_organization_id,buyer_organization_id,buyer_user_id,message)
 values(p_inquiry_id,p_listing_id,v_listing.organization_id,p_buyer_organization_id,(select auth.uid()),trim(p_message)) returning id into v_id;
 insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
 select om.user_id,v_listing.organization_id,'marketplace_inquiry','Nouvelle demande marketplace','Un acheteur a envoyé une demande concernant votre annonce.',jsonb_build_object('listing_id',p_listing_id,'inquiry_id',v_id)
 from public.organization_members om where om.organization_id=v_listing.organization_id and om.status='active' and om.role_key in ('owner','admin');
 return v_id;
end $$;

create function public.respond_marketplace_inquiry(p_inquiry_id uuid,p_response text) returns void
language plpgsql security definer set search_path=''
as $$
declare v_inquiry public.marketplace_inquiries%rowtype;
begin
 select * into v_inquiry from public.marketplace_inquiries where id=p_inquiry_id for update;
 if not found or not public.has_organization_permission(v_inquiry.seller_organization_id,'marketplace.manage') then raise exception 'marketplace_inquiry_forbidden' using errcode='42501'; end if;
 if v_inquiry.status<>'open' or length(trim(coalesce(p_response,'')))<3 then raise exception 'marketplace_response_invalid' using errcode='22023'; end if;
 update public.marketplace_inquiries set status='responded',response_body=trim(p_response),responded_by=(select auth.uid()),responded_at=now() where id=p_inquiry_id;
 insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
 values(v_inquiry.buyer_user_id,v_inquiry.buyer_organization_id,'marketplace_response','Réponse à votre demande','Le vendeur a répondu à votre demande marketplace.',jsonb_build_object('inquiry_id',p_inquiry_id));
end $$;

create function public.create_technical_article(
 p_organization_id uuid,p_title text,p_summary text,p_content text,p_category text,p_tags text[] default '{}',
 p_source_name text default null,p_source_url text default null,p_article_id uuid default gen_random_uuid()
) returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid;
begin
 if (select auth.uid()) is null or p_organization_id is null or not public.has_organization_permission(p_organization_id,'knowledge.manage') then raise exception 'knowledge_management_forbidden' using errcode='42501'; end if;
 if p_article_id is null or length(trim(coalesce(p_title,'')))<3 or length(trim(coalesce(p_content,'')))<30 or length(trim(coalesce(p_category,'')))<2 then raise exception 'technical_article_invalid' using errcode='22023'; end if;
 insert into public.technical_articles(id,organization_id,author_id,title,summary,content,category,tags,source_name,source_url)
 values(p_article_id,p_organization_id,(select auth.uid()),trim(p_title),nullif(trim(coalesce(p_summary,'')),''),trim(p_content),trim(p_category),coalesce(p_tags,'{}'),nullif(trim(coalesce(p_source_name,'')),''),p_source_url)
 returning id into v_id;
 return v_id;
end $$;

create function public.publish_technical_article(p_article_id uuid) returns void
language plpgsql security definer set search_path=''
as $$
declare v_article public.technical_articles%rowtype;
begin
 select * into v_article from public.technical_articles where id=p_article_id for update;
 if not found or v_article.organization_id is null or not public.has_organization_permission(v_article.organization_id,'knowledge.manage') then raise exception 'knowledge_article_publish_forbidden' using errcode='42501'; end if;
 update public.technical_articles set status='published',updated_at=now() where id=p_article_id;
end $$;

revoke all on function public.create_marketplace_listing(uuid,text,text,text,numeric,text,text,text,text,text,uuid) from public,anon;
revoke all on function public.set_marketplace_listing_status(uuid,text) from public,anon;
revoke all on function public.create_marketplace_inquiry(uuid,text,uuid,uuid) from public,anon;
revoke all on function public.respond_marketplace_inquiry(uuid,text) from public,anon;
revoke all on function public.create_technical_article(uuid,text,text,text,text,text[],text,text,uuid) from public,anon;
revoke all on function public.publish_technical_article(uuid) from public,anon;
grant execute on function public.create_marketplace_listing(uuid,text,text,text,numeric,text,text,text,text,text,uuid) to authenticated;
grant execute on function public.set_marketplace_listing_status(uuid,text) to authenticated;
grant execute on function public.create_marketplace_inquiry(uuid,text,uuid,uuid) to authenticated;
grant execute on function public.respond_marketplace_inquiry(uuid,text) to authenticated;
grant execute on function public.create_technical_article(uuid,text,text,text,text,text[],text,text,uuid) to authenticated;
grant execute on function public.publish_technical_article(uuid) to authenticated;
