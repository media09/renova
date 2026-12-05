create or replace function public.create_marketplace_inquiry(p_listing_id uuid,p_message text,p_buyer_organization_id uuid default null,p_inquiry_id uuid default gen_random_uuid())
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_listing public.marketplace_listings%rowtype;v_id uuid;
begin
 if (select auth.uid()) is null then raise exception 'authentication_required' using errcode='42501'; end if;
 select * into v_listing from public.marketplace_listings where id=p_listing_id and status='published';
 if not found then raise exception 'marketplace_listing_unavailable' using errcode='P0002'; end if;
 if v_listing.created_by=(select auth.uid()) or p_buyer_organization_id=v_listing.organization_id then raise exception 'cannot_inquire_on_own_listing' using errcode='42501'; end if;
 if p_buyer_organization_id is not null and not public.is_organization_member(p_buyer_organization_id) then raise exception 'buyer_organization_forbidden' using errcode='42501'; end if;
 if length(trim(coalesce(p_message,'')))<5 then raise exception 'marketplace_inquiry_message_required' using errcode='22023'; end if;
 insert into public.marketplace_inquiries(id,listing_id,seller_organization_id,buyer_organization_id,buyer_user_id,message)
 values(p_inquiry_id,p_listing_id,v_listing.organization_id,p_buyer_organization_id,(select auth.uid()),trim(p_message)) returning id into v_id;
 insert into public.user_notifications(user_id,organization_id,category,title,body,payload)
 select om.user_id,v_listing.organization_id,'marketplace_inquiry','Nouvelle demande marketplace','Un acheteur a envoyé une demande concernant votre annonce.',jsonb_build_object('listing_id',p_listing_id,'inquiry_id',v_id)
 from public.organization_members om where om.organization_id=v_listing.organization_id and om.status='active' and om.role_key in ('owner','admin');
 return v_id;
end $$;