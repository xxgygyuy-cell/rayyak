-- Phase 4: administration console support. Every privileged RPC checks is_admin(),
-- which itself requires an AAL2 (MFA) JWT.
begin;

create or replace function public.admin_overview()
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'admin MFA session required' using errcode = '42501'; end if;
  return jsonb_build_object(
    'products', (select count(*) from public.products),
    'stores', (select count(*) from public.stores),
    'reviews', (select count(*) from public.reviews),
    'pending_verifications', (select count(*) from public.verification_requests where status='pending'),
    'open_messages', (select count(*) from public.contact_messages where status <> 'closed'),
    'pending_product_requests', (select count(*) from public.product_requests where status='pending'),
    'pending_store_requests', (select count(*) from public.store_requests where status='pending'),
    'users', (select count(*) from public.profiles)
  );
end;
$$;

create or replace function public.admin_log_action(p_action text, p_target_type text default null, p_target_id text default null, p_details jsonb default '{}'::jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'admin MFA session required' using errcode = '42501'; end if;
  insert into public.admin_audit_logs(actor_id, action, target_type, target_id, details)
  values(auth.uid(), left(p_action,120), left(p_target_type,80), left(p_target_id,200), coalesce(p_details,'{}'::jsonb));
end;
$$;

revoke all on function public.admin_overview() from public, anon;
revoke all on function public.admin_log_action(text,text,text,jsonb) from public, anon;
grant execute on function public.admin_overview() to authenticated;
grant execute on function public.admin_log_action(text,text,text,jsonb) to authenticated;

-- Ensure administrative tables are only writable through MFA-gated RLS.
create policy verification_admin_read_all on public.verification_requests for select to authenticated using (public.is_admin());
create policy reports_admin_read on public.review_reports for select to authenticated using (public.is_admin());
create policy store_reports_admin_read on public.store_reports for select to authenticated using (public.is_admin());

commit;
