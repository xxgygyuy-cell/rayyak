-- Run in Supabase SQL Editor after applying migrations 001..007.
-- These are read-only release checks; each query should return the expected result.

-- 1) Required tables exist.
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name = any (array[
    'profiles','products','stores','reviews','verification_requests',
    'posts','site_settings','admin_audit_logs','price_alerts'
  ])
order by table_name;

-- 2) Private invoice bucket must not be public.
select id, name, public
from storage.buckets
where id = 'purchase-invoices';

-- 3) Admin helpers must be SECURITY DEFINER.
select p.proname, p.prosecdef
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in ('is_admin','admin_overview','decide_verification','moderate_review');

-- 4) Verify the configured owner allowlist without exposing it to public clients.
-- Run only as project owner in the SQL editor.
select email, created_at
from public.admin_emails;

-- 5) Ensure no accidental public access policy exists for invoice objects.
select policyname, roles, cmd
from pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
  and (qual ilike '%purchase-invoices%' or with_check ilike '%purchase-invoices%');
