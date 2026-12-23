-- Run in Supabase SQL Editor against a disposable test project after migrations.
-- This verifies that a normal authenticated user cannot promote their own profile.
-- Replace the UUID with an existing non-admin test user's auth.users.id.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000001","role":"authenticated","aal":"aal2"}', true);

do $$
begin
  begin
    update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-000000000001';
    raise exception 'FAIL: normal user unexpectedly changed role';
  exception
    when insufficient_privilege then
      raise notice 'PASS: column privilege blocks role escalation';
    when others then
      if sqlstate = '42501' then
        raise notice 'PASS: database policy/trigger blocks role escalation';
      else
        raise;
      end if;
  end;
end;
$$;
rollback;
