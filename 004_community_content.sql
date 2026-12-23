begin;

create table public.questions (
  id uuid primary key default extensions.gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 5 and 2000),
  status text not null default 'published' check (status in ('published','hidden','deleted')),
  created_at timestamptz not null default now()
);
create table public.answers (
  id uuid primary key default extensions.gen_random_uuid(),
  question_id uuid not null references public.questions(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 3000),
  status text not null default 'published' check (status in ('published','hidden','deleted')),
  created_at timestamptz not null default now()
);
create table public.store_replies (
  id uuid primary key default extensions.gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  review_id uuid not null references public.reviews(id) on delete cascade,
  author_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 3000),
  status text not null default 'published' check (status in ('published','hidden','deleted')),
  created_at timestamptz not null default now(),
  unique(review_id)
);

create table public.product_requests (
  id uuid primary key default extensions.gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_name text not null,
  brand text,
  model text,
  details text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now()
);
create table public.store_requests (
  id uuid primary key default extensions.gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  store_name text not null,
  website_url text,
  details text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now()
);
create table public.contact_messages (
  id uuid primary key default extensions.gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  email extensions.citext,
  subject text not null,
  body text not null check (char_length(body) between 5 and 10000),
  status text not null default 'open' check (status in ('open','in_progress','closed')),
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default extensions.gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_unread_idx on public.notifications(user_id, created_at desc) where read_at is null;

create table public.user_badges (
  user_id uuid not null references auth.users(id) on delete cascade,
  badge_key text not null,
  earned_at timestamptz not null default now(),
  primary key(user_id, badge_key)
);
create table public.points_ledger (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  points integer not null check (points > 0),
  reason text not null,
  source_type text not null,
  source_id text not null,
  created_at timestamptz not null default now(),
  unique(user_id, source_type, source_id, reason)
);

create table public.posts (
  id uuid primary key default extensions.gen_random_uuid(),
  author_id uuid references auth.users(id) on delete set null,
  title text not null,
  slug text not null unique,
  excerpt text,
  body jsonb not null default '[]'::jsonb,
  cover_path text,
  status text not null default 'draft' check (status in ('draft','scheduled','published','archived','deleted')),
  is_pinned boolean not null default false,
  show_as_banner boolean not null default false,
  scheduled_at timestamptz,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index posts_published_idx on public.posts(published_at desc) where status='published';

create table public.site_settings (
  key text primary key,
  value jsonb not null,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
create table public.homepage_sections (
  id uuid primary key default extensions.gen_random_uuid(),
  section_key text not null unique,
  title text,
  config jsonb not null default '{}'::jsonb,
  sort_order integer not null default 0,
  is_enabled boolean not null default true
);
create table public.featured_products (
  product_id uuid primary key references public.products(id) on delete cascade,
  sort_order integer not null default 0,
  starts_at timestamptz,
  ends_at timestamptz
);
create table public.legal_pages (
  slug text primary key check (slug in ('privacy','terms')),
  title text not null,
  body jsonb not null default '[]'::jsonb,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
create table public.sponsored_content (
  id uuid primary key default extensions.gen_random_uuid(),
  title text not null,
  destination_url text not null,
  disclosure_label text not null default 'محتوى إعلاني',
  is_active boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now()
);

create trigger posts_touch_updated_at before update on public.posts for each row execute function private.touch_updated_at();

-- Points are awarded only once for an approved/verified review or useful contribution.
create or replace function private.award_review_points()
returns trigger language plpgsql security definer set search_path = '' as $$
declare award integer := 0;
begin
  if new.moderation_status = 'published' and old.moderation_status <> 'published' then
    award := 5;
    insert into public.points_ledger(user_id, points, reason, source_type, source_id)
    values(new.user_id, award, 'approved_review', 'review', new.id::text)
    on conflict do nothing;
    if found then
      update public.profiles set points = points + award,
        level = greatest(1, floor(sqrt((points + award)::numeric / 100))::integer + 1)
      where id = new.user_id;
    end if;
  end if;
  if new.verification_status = 'verified' and old.verification_status <> 'verified'
     and new.moderation_status = 'published' then
    award := 15;
    insert into public.points_ledger(user_id, points, reason, source_type, source_id)
    values(new.user_id, award, 'verified_review_bonus', 'review', new.id::text)
    on conflict do nothing;
    if found then
      update public.profiles set points = points + award,
        level = greatest(1, floor(sqrt((points + award)::numeric / 100))::integer + 1)
      where id = new.user_id;
    end if;
  end if;
  return new;
end;
$$;
create trigger reviews_award_points after update of moderation_status, verification_status on public.reviews
for each row execute function private.award_review_points();

alter table public.questions enable row level security;
alter table public.answers enable row level security;
alter table public.store_replies enable row level security;
alter table public.product_requests enable row level security;
alter table public.store_requests enable row level security;
alter table public.contact_messages enable row level security;
alter table public.notifications enable row level security;
alter table public.user_badges enable row level security;
alter table public.points_ledger enable row level security;
alter table public.posts enable row level security;
alter table public.site_settings enable row level security;
alter table public.homepage_sections enable row level security;
alter table public.featured_products enable row level security;
alter table public.legal_pages enable row level security;
alter table public.sponsored_content enable row level security;

create policy questions_public_read on public.questions for select to anon, authenticated using (status='published' or user_id=(select auth.uid()) or public.is_admin());
create policy questions_insert_own on public.questions for insert to authenticated with check (user_id=(select auth.uid()) and status='published');
create policy questions_update_own on public.questions for update to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy questions_admin_all on public.questions for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy answers_public_read on public.answers for select to anon, authenticated using (status='published' or user_id=(select auth.uid()) or public.is_admin());
create policy answers_insert_own on public.answers for insert to authenticated with check (user_id=(select auth.uid()) and status='published');
create policy answers_update_own on public.answers for update to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy answers_admin_all on public.answers for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy store_replies_public_read on public.store_replies for select to anon, authenticated using (status='published' or author_id=(select auth.uid()) or public.is_admin());
create policy store_replies_insert_author on public.store_replies for insert to authenticated with check (author_id=(select auth.uid()) and exists(select 1 from public.reviews r where r.id=review_id and r.store_id=store_id));
create policy store_replies_admin_all on public.store_replies for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy product_requests_owner_read on public.product_requests for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());
create policy product_requests_insert on public.product_requests for insert to authenticated with check (user_id=(select auth.uid()) and status='pending');
create policy product_requests_admin_all on public.product_requests for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy store_requests_owner_read on public.store_requests for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());
create policy store_requests_insert on public.store_requests for insert to authenticated with check (user_id=(select auth.uid()) and status='pending');
create policy store_requests_admin_all on public.store_requests for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy contact_insert_any on public.contact_messages for insert to anon, authenticated with check (user_id is null or user_id=(select auth.uid()));
create policy contact_owner_read on public.contact_messages for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());
create policy contact_admin_update on public.contact_messages for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy notifications_owner_all on public.notifications for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy badges_public_read on public.user_badges for select to anon, authenticated using (true);
create policy points_owner_read on public.points_ledger for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());
create policy posts_public_read on public.posts for select to anon, authenticated using (status='published' and (published_at is null or published_at <= now()) or public.is_admin());
create policy posts_admin_all on public.posts for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy settings_public_read on public.site_settings for select to anon, authenticated using (key not like 'private.%' or public.is_admin());
create policy settings_admin_all on public.site_settings for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy homepage_public_read on public.homepage_sections for select to anon, authenticated using (is_enabled or public.is_admin());
create policy homepage_admin_all on public.homepage_sections for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy featured_public_read on public.featured_products for select to anon, authenticated using (true);
create policy featured_admin_all on public.featured_products for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy legal_public_read on public.legal_pages for select to anon, authenticated using (true);
create policy legal_admin_all on public.legal_pages for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy sponsored_public_read on public.sponsored_content for select to anon, authenticated using (is_active and (starts_at is null or starts_at <= now()) and (ends_at is null or ends_at > now()) or public.is_admin());
create policy sponsored_admin_all on public.sponsored_content for all to authenticated using (public.is_admin()) with check (public.is_admin());

commit;
