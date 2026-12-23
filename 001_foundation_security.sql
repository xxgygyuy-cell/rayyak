-- Rayyak / Phase 1
-- Run with Supabase CLI: supabase db push
-- Requires Supabase-managed auth, storage, and pg_cron (optional for later jobs).

begin;

create extension if not exists pgcrypto with schema extensions;
create extension if not exists citext with schema extensions;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create type public.app_role as enum ('user', 'moderator', 'admin');
create type public.account_status as enum ('active', 'banned', 'suspended');

create table public.admin_emails (
  email extensions.citext primary key,
  created_at timestamptz not null default now(),
  note text
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text not null default 'مستخدم رأيّك',
  avatar_path text,
  bio text,
  role public.app_role not null default 'user',
  status public.account_status not null default 'active',
  points bigint not null default 0 check (points >= 0),
  level integer not null default 1 check (level >= 1),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint username_format check (username is null or username ~ '^[A-Za-z0-9_]{3,24}$')
);

create table public.admin_audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  target_type text,
  target_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.admin_login_attempts (
  id bigint generated always as identity primary key,
  email_hash text not null,
  succeeded boolean not null default false,
  attempted_at timestamptz not null default now()
);
create index admin_login_attempts_email_time_idx on public.admin_login_attempts(email_hash, attempted_at desc);
create index admin_audit_logs_created_idx on public.admin_audit_logs(created_at desc);

create or replace function private.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create or replace function private.has_verified_google_identity(p_user_id uuid)
returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (
    select 1 from auth.identities i
    where i.user_id = p_user_id
      and i.provider = 'google'
      and lower(coalesce(i.identity_data->>'email_verified', 'false')) = 'true'
  );
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer
set search_path = '' as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'::public.app_role
      and p.status = 'active'::public.account_status
  ) and coalesce((select auth.jwt()->>'aal'), 'aal1') = 'aal2';
$$;

create or replace function private.protect_profile_privileges()
returns trigger language plpgsql security definer
set search_path = '' as $$
declare
  permitted text := coalesce(current_setting('rayyak.role_change', true), '');
begin
  if new.role is distinct from old.role and permitted <> 'allowed' then
    raise exception 'role changes are restricted to protected database functions' using errcode = '42501';
  end if;
  if new.status is distinct from old.status and permitted <> 'allowed' then
    raise exception 'account status changes are restricted' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger profiles_protect_privileges
before update on public.profiles
for each row execute function private.protect_profile_privileges();

create or replace function private.handle_new_auth_user()
returns trigger language plpgsql security definer
set search_path = '' as $$
declare
  confirmed boolean;
  allowed boolean;
  banned boolean := false;
begin
  insert into public.profiles(id, display_name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'full_name',''), nullif(new.raw_user_meta_data->>'name',''), 'مستخدم رأيّك'))
  on conflict (id) do nothing;

  confirmed := new.email_confirmed_at is not null
    or private.has_verified_google_identity(new.id);
  select exists(select 1 from public.admin_emails a where a.email = new.email)
    into allowed;
  select coalesce(p.status <> 'active'::public.account_status, false)
    into banned from public.profiles p where p.id = new.id;

  perform set_config('rayyak.role_change', 'allowed', true);
  update public.profiles
    set role = case when allowed and confirmed and not coalesce(banned, false)
                    then 'admin'::public.app_role else 'user'::public.app_role end
    where id = new.id;
  perform set_config('rayyak.role_change', '', true);
  return new;
end;
$$;

create trigger on_auth_user_created_or_verified
after insert or update of email_confirmed_at, email on auth.users
for each row execute function private.handle_new_auth_user();

create or replace function public.set_user_role(p_user_id uuid, p_role public.app_role)
returns void language plpgsql security definer
set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'admin MFA session required' using errcode = '42501';
  end if;
  if p_role = 'admin'::public.app_role then
    if not exists (
      select 1 from auth.users u
      where u.id = p_user_id
        and (u.email_confirmed_at is not null or private.has_verified_google_identity(u.id))
        and exists(select 1 from public.admin_emails a where a.email = u.email)
    ) then
      raise exception 'target user is not eligible for admin role' using errcode = '42501';
    end if;
  end if;
  perform set_config('rayyak.role_change', 'allowed', true);
  update public.profiles set role = p_role where id = p_user_id;
  perform set_config('rayyak.role_change', '', true);
  insert into public.admin_audit_logs(actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'set_user_role', 'profile', p_user_id::text, jsonb_build_object('role', p_role));
end;
$$;

create or replace function public.set_user_status(p_user_id uuid, p_status public.account_status)
returns void language plpgsql security definer
set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'admin MFA session required' using errcode = '42501'; end if;
  perform set_config('rayyak.role_change', 'allowed', true);
  update public.profiles set status = p_status,
    role = case when p_status = 'active'::public.account_status then role else 'user'::public.app_role end
  where id = p_user_id;
  perform set_config('rayyak.role_change', '', true);
  insert into public.admin_audit_logs(actor_id, action, target_type, target_id, details)
  values (auth.uid(), 'set_user_status', 'profile', p_user_id::text, jsonb_build_object('status', p_status));
end;
$$;

create or replace function public.record_admin_login_attempt(p_email text, p_succeeded boolean)
returns boolean language plpgsql security definer
set search_path = '' as $$
declare
  digest text;
  attempts integer;
begin
  digest := encode(extensions.digest(lower(trim(coalesce(p_email,''))), 'sha256'), 'hex');
  select count(*) into attempts from public.admin_login_attempts
  where email_hash = digest and attempted_at > now() - interval '15 minutes';
  if attempts >= 10 then return false; end if;
  insert into public.admin_login_attempts(email_hash, succeeded) values (digest, p_succeeded);
  return true;
end;
$$;

create trigger profiles_touch_updated_at before update on public.profiles
for each row execute function private.touch_updated_at();

-- Column-level privilege boundary: no client can update role or status.
revoke all on public.admin_emails from anon, authenticated;
revoke update on public.profiles from anon, authenticated;
grant select, insert on public.profiles to authenticated;
grant update (username, display_name, avatar_path, bio) on public.profiles to authenticated;
grant select on public.profiles to anon;
revoke all on public.admin_audit_logs, public.admin_login_attempts from anon, authenticated;
revoke all on function public.set_user_role(uuid, public.app_role) from public, anon, authenticated;
revoke all on function public.set_user_status(uuid, public.account_status) from public, anon, authenticated;
revoke all on function public.record_admin_login_attempt(text, boolean) from public, anon, authenticated;
grant execute on function public.set_user_role(uuid, public.app_role) to authenticated;
grant execute on function public.set_user_status(uuid, public.account_status) to authenticated;
grant execute on function public.record_admin_login_attempt(text, boolean) to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;

alter table public.profiles enable row level security;
alter table public.admin_emails enable row level security;
alter table public.admin_audit_logs enable row level security;
alter table public.admin_login_attempts enable row level security;

create policy profiles_public_read on public.profiles for select to anon, authenticated using (true);
create policy profiles_insert_self on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy profiles_update_self on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy admin_audit_admin_read on public.admin_audit_logs for select to authenticated using (public.is_admin());

commit;
