begin;

create table public.reviews (
  id uuid primary key default extensions.gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  store_id uuid references public.stores(id) on delete set null,
  user_id uuid not null references auth.users(id) on delete cascade,
  product_rating smallint not null check (product_rating between 1 and 5),
  store_rating smallint check (store_rating is null or store_rating between 1 and 5),
  delivery_rating smallint check (delivery_rating is null or delivery_rating between 1 and 5),
  warranty_rating smallint check (warranty_rating is null or warranty_rating between 1 and 5),
  service_rating smallint check (service_rating is null or service_rating between 1 and 5),
  pros text,
  cons text,
  body text not null check (char_length(body) between 20 and 5000),
  purchase_price numeric(12,2) check (purchase_price is null or purchase_price > 0),
  currency char(3) not null default 'EGP',
  purchase_place text,
  purchase_date date,
  verification_status text not null default 'unverified' check (verification_status in ('unverified','pending','verified','rejected')),
  moderation_status text not null default 'published' check (moderation_status in ('published','hidden','deleted','pending')),
  helpful_count integer not null default 0 check (helpful_count >= 0),
  is_after_six_months boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(user_id, product_id)
);
create index reviews_product_created_idx on public.reviews(product_id, created_at desc) where moderation_status = 'published';
create index reviews_store_idx on public.reviews(store_id, created_at desc);
create index reviews_user_idx on public.reviews(user_id, created_at desc);

create table public.review_photos (
  id uuid primary key default extensions.gen_random_uuid(),
  review_id uuid not null references public.reviews(id) on delete cascade,
  storage_path text not null,
  created_at timestamptz not null default now()
);
create table public.review_videos (
  id uuid primary key default extensions.gen_random_uuid(),
  review_id uuid not null references public.reviews(id) on delete cascade,
  storage_path text not null,
  duration_seconds integer not null check (duration_seconds between 1 and 90),
  created_at timestamptz not null default now()
);

create table public.verification_requests (
  id uuid primary key default extensions.gen_random_uuid(),
  review_id uuid not null unique references public.reviews(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  invoice_path text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewer_id uuid references auth.users(id) on delete set null,
  decision_reason text,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);
create index verification_queue_idx on public.verification_requests(created_at) where status = 'pending';

create table public.review_votes (
  review_id uuid not null references public.reviews(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  is_helpful boolean not null,
  created_at timestamptz not null default now(),
  primary key(review_id, user_id)
);

create table public.review_reports (
  id uuid primary key default extensions.gen_random_uuid(),
  review_id uuid references public.reviews(id) on delete cascade,
  reported_user_id uuid references auth.users(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reason text not null,
  details text,
  status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now(),
  check (review_id is not null or reported_user_id is not null)
);

create table public.store_reports (
  id uuid primary key default extensions.gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reason text not null,
  details text,
  evidence_url text,
  status text not null default 'open' check (status in ('open','reviewing','confirmed','dismissed')),
  created_at timestamptz not null default now()
);

create table public.after_six_month_surveys (
  id uuid primary key default extensions.gen_random_uuid(),
  review_id uuid not null unique references public.reviews(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  still_works boolean not null,
  notes text,
  answered_at timestamptz not null default now()
);

create or replace function private.enforce_review_limits()
returns trigger language plpgsql security definer set search_path = '' as $$
declare daily_count integer;
begin
  if new.user_id is distinct from auth.uid() and not public.is_admin() then
    raise exception 'cannot create review for another user' using errcode = '42501';
  end if;
  select count(*) into daily_count from public.reviews
    where user_id = new.user_id and created_at >= date_trunc('day', now());
  if tg_op = 'INSERT' and daily_count >= 5 and not public.is_admin() then
    raise exception 'daily review limit reached' using errcode = '23514';
  end if;
  if tg_op = 'INSERT' and exists(select 1 from public.reviews r where r.user_id=new.user_id and r.product_id=new.product_id) then
    raise exception 'one review per user per product' using errcode = '23505';
  end if;
  return new;
end;
$$;
create trigger reviews_enforce_limits before insert on public.reviews for each row execute function private.enforce_review_limits();
create trigger reviews_touch_updated_at before update on public.reviews for each row execute function private.touch_updated_at();

create or replace function private.refresh_helpful_count()
returns trigger language plpgsql security definer set search_path = '' as $$
declare rid uuid;
begin
  rid := coalesce(new.review_id, old.review_id);
  update public.reviews set helpful_count = (select count(*) from public.review_votes v where v.review_id = rid and v.is_helpful)
  where id = rid;
  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;
create trigger review_votes_refresh after insert or update or delete on public.review_votes for each row execute function private.refresh_helpful_count();

create or replace function public.decide_verification(p_request_id uuid, p_approve boolean, p_reason text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare req public.verification_requests%rowtype;
begin
  if not public.is_admin() then raise exception 'admin MFA session required' using errcode = '42501'; end if;
  select * into req from public.verification_requests where id = p_request_id for update;
  if not found or req.status <> 'pending' then raise exception 'verification request not pending'; end if;
  update public.verification_requests set status = case when p_approve then 'approved' else 'rejected' end,
    reviewer_id = auth.uid(), decision_reason = p_reason, decided_at = now() where id = p_request_id;
  update public.reviews set verification_status = case when p_approve then 'verified' else 'rejected' end where id = req.review_id;
  insert into public.admin_audit_logs(actor_id, action, target_type, target_id, details)
  values(auth.uid(), 'decide_verification', 'verification_request', p_request_id::text,
    jsonb_build_object('approved',p_approve,'reason',p_reason,'invoice_path',req.invoice_path));
  -- Invoice deletion is performed by the trusted Edge Function after this transaction.
end;
$$;
revoke all on function public.decide_verification(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.decide_verification(uuid, boolean, text) to authenticated;

create or replace function public.moderate_review(p_review_id uuid, p_status text, p_reason text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'admin MFA session required' using errcode = '42501'; end if;
  if p_status not in ('published','hidden','deleted','pending') then raise exception 'invalid moderation status'; end if;
  update public.reviews set moderation_status=p_status where id=p_review_id;
  if not found then raise exception 'review not found'; end if;
  insert into public.admin_audit_logs(actor_id, action, target_type, target_id, details)
  values(auth.uid(), 'moderate_review', 'review', p_review_id::text, jsonb_build_object('status',p_status,'reason',p_reason));
end;
$$;
revoke all on function public.moderate_review(uuid, text, text) from public, anon, authenticated;
grant execute on function public.moderate_review(uuid, text, text) to authenticated;

alter table public.reviews enable row level security;
alter table public.review_photos enable row level security;
alter table public.review_videos enable row level security;
alter table public.verification_requests enable row level security;
alter table public.review_votes enable row level security;
alter table public.review_reports enable row level security;
alter table public.store_reports enable row level security;
alter table public.after_six_month_surveys enable row level security;

create policy reviews_read_published on public.reviews for select to anon, authenticated using (moderation_status='published' or user_id=(select auth.uid()) or public.is_admin());
create policy reviews_insert_own on public.reviews for insert to authenticated with check (user_id=(select auth.uid()) and moderation_status='published' and verification_status='unverified');
create policy reviews_update_own on public.reviews for update to authenticated using (user_id=(select auth.uid()) and public.is_admin() = false) with check (user_id=(select auth.uid()) and moderation_status='published' and verification_status in ('unverified','pending','rejected'));
create policy reviews_admin_all on public.reviews for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy reviews_delete_own on public.reviews for delete to authenticated using (user_id=(select auth.uid()));
create policy review_photos_read on public.review_photos for select to anon, authenticated using (exists(select 1 from public.reviews r where r.id=review_id and (r.moderation_status='published' or r.user_id=(select auth.uid()))) or public.is_admin());
create policy review_photos_owner_insert on public.review_photos for insert to authenticated with check (exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid())));
create policy review_photos_owner_delete on public.review_photos for delete to authenticated using (exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid())));
create policy review_videos_read on public.review_videos for select to anon, authenticated using (exists(select 1 from public.reviews r where r.id=review_id and (r.moderation_status='published' or r.user_id=(select auth.uid()))) or public.is_admin());
create policy review_videos_owner_insert on public.review_videos for insert to authenticated with check (exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid())));
create policy verification_owner_read on public.verification_requests for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());
create policy verification_owner_insert on public.verification_requests for insert to authenticated with check (user_id=(select auth.uid()) and status='pending' and exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid())));
create policy verification_admin_update on public.verification_requests for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy votes_read on public.review_votes for select to anon, authenticated using (true);
create policy votes_owner_all on public.review_votes for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy review_reports_insert on public.review_reports for insert to authenticated with check (reporter_id=(select auth.uid()));
create policy review_reports_owner_read on public.review_reports for select to authenticated using (reporter_id=(select auth.uid()) or public.is_admin());
create policy review_reports_admin_update on public.review_reports for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy store_reports_insert on public.store_reports for insert to authenticated with check (reporter_id=(select auth.uid()));
create policy store_reports_owner_read on public.store_reports for select to authenticated using (reporter_id=(select auth.uid()) or public.is_admin());
create policy store_reports_admin_all on public.store_reports for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy surveys_owner_all on public.after_six_month_surveys for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));

commit;
