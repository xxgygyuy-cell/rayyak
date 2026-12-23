begin;

create table public.categories (
  id uuid primary key default extensions.gen_random_uuid(),
  name_ar text not null,
  slug text not null unique,
  description text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.products (
  id uuid primary key default extensions.gen_random_uuid(),
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  brand text,
  model text,
  slug text not null unique,
  description text,
  specifications jsonb not null default '{}'::jsonb,
  image_path text,
  status text not null default 'published' check (status in ('draft','published','hidden')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index products_category_idx on public.products(category_id);
create index products_name_search_idx on public.products using gin (to_tsvector('simple', coalesce(name,'') || ' ' || coalesce(brand,'') || ' ' || coalesce(model,'')));

create table public.product_images (
  id uuid primary key default extensions.gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  storage_path text not null,
  alt_text text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique(product_id, storage_path)
);

create table public.stores (
  id uuid primary key default extensions.gen_random_uuid(),
  name text not null,
  slug text not null unique,
  website_url text,
  logo_path text,
  description text,
  status text not null default 'published' check (status in ('draft','published','hidden')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index stores_name_search_idx on public.stores using gin (to_tsvector('simple', coalesce(name,'')));

create table public.store_products (
  id uuid primary key default extensions.gen_random_uuid(),
  store_id uuid not null references public.stores(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  price numeric(12,2) check (price is null or price >= 0),
  currency char(3) not null default 'EGP',
  product_url text,
  availability text not null default 'unknown' check (availability in ('in_stock','out_of_stock','preorder','unknown')),
  updated_at timestamptz not null default now(),
  unique(store_id, product_id)
);

create table public.product_prices (
  id bigint generated always as identity primary key,
  product_id uuid not null references public.products(id) on delete cascade,
  store_id uuid not null references public.stores(id) on delete cascade,
  submitted_by uuid references auth.users(id) on delete set null,
  price numeric(12,2) not null check (price > 0),
  currency char(3) not null default 'EGP',
  source_url text,
  observed_at timestamptz not null default now(),
  approved boolean not null default false
);
create index product_prices_history_idx on public.product_prices(product_id, store_id, observed_at desc);

create table public.price_alerts (
  id uuid primary key default extensions.gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  target_price numeric(12,2) check (target_price is null or target_price > 0),
  currency char(3) not null default 'EGP',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique(user_id, product_id)
);

create trigger products_touch_updated_at before update on public.products for each row execute function private.touch_updated_at();
create trigger stores_touch_updated_at before update on public.stores for each row execute function private.touch_updated_at();

insert into public.categories(name_ar, slug, sort_order) values
('موبايلات','mobiles',10),('كمبيوتر ولابتوب','computers',20),('إلكترونيات','electronics',30),
('أجهزة منزلية','home-appliances',40),('أزياء','fashion',50),('العناية الشخصية','personal-care',60),
('أثاث وديكور','furniture',70),('ألعاب','gaming',80),('سيارات وإكسسوارات','automotive',90),('أخرى','other',100)
on conflict (slug) do nothing;

alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.product_images enable row level security;
alter table public.stores enable row level security;
alter table public.store_products enable row level security;
alter table public.product_prices enable row level security;
alter table public.price_alerts enable row level security;

create policy categories_read_active on public.categories for select to anon, authenticated using (is_active or public.is_admin());
create policy categories_admin_all on public.categories for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy products_read_published on public.products for select to anon, authenticated using (status = 'published' or public.is_admin());
create policy products_admin_all on public.products for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy product_images_read on public.product_images for select to anon, authenticated using (exists(select 1 from public.products p where p.id = product_id and p.status = 'published') or public.is_admin());
create policy product_images_admin_all on public.product_images for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy stores_read_published on public.stores for select to anon, authenticated using (status = 'published' or public.is_admin());
create policy stores_admin_all on public.stores for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy store_products_read on public.store_products for select to anon, authenticated using (exists(select 1 from public.products p where p.id = product_id and p.status='published') or public.is_admin());
create policy store_products_admin_all on public.store_products for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy prices_read_approved on public.product_prices for select to anon, authenticated using (approved or public.is_admin());
create policy prices_insert_self on public.product_prices for insert to authenticated with check (submitted_by = (select auth.uid()) and approved = false);
create policy prices_admin_all on public.product_prices for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy price_alerts_owner_all on public.price_alerts for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

commit;
