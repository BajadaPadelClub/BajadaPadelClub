-- Server-side permission tests for the Supabase rules (RLS + RPC). Run in Supabase → SQL Editor → Run.
-- Everything runs inside one transaction that is ROLLED BACK, so no data changes. "Success" = all checks passed;
-- a failing check stops with a message starting with the test number (T1…T9).
begin;
insert into auth.users (id, email, aud, role) values
  ('00000000-0000-0000-0000-00000000a001', 'test-owner@x3.test', 'authenticated', 'authenticated'),
  ('00000000-0000-0000-0000-00000000a002', 'test-player@x3.test', 'authenticated', 'authenticated');
create or replace function pg_temp.act(u uuid) returns void language plpgsql as $$ begin
  if u is null then perform set_config('role', 'anon', true); perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  else perform set_config('role', 'authenticated', true); perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated', 'email', 'x@x3.test')::text, true); end if; end $$;
insert into public.clubs (id, name, owner, code, status) values ('00000000-0000-0000-0000-0000000000c1', 'Test Club', '00000000-0000-0000-0000-00000000a001', 'TESTCD01', 'active');
insert into public.members (club_id, user_id, role, status) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000a001', 'owner', 'active'),
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000a002', 'viewer', 'active');
insert into public.club_kv (club_id, id, data) values ('00000000-0000-0000-0000-0000000000c1', 'x', '{"pay":{}}'), ('00000000-0000-0000-0000-0000000000c1', 'cur', '"t1"');
insert into public.live (code, owner, data) values ('livecodeT', '00000000-0000-0000-0000-00000000a001', '{"t":"Night"}');
insert into public.inbox (code, kind, data) values ('TESTCD01', 'reg', '{"ph":"0100"}'), ('TESTCD01', 'lfg', '{"n":"A"}');
-- T1 anonymous visitors cannot list tables, only read one live row by its code
select pg_temp.act(null);
do $$ begin
  begin perform 1 from public.live limit 1; raise exception 'T1 FAIL: anon can list live'; exception when insufficient_privilege then null; end;
  if (public.live_get('livecodeT') ->> 't') is distinct from 'Night' then raise exception 'T1 FAIL: live_get'; end if; end $$;
-- T2 anonymous visitors cannot read private inbox rows (phone numbers)
do $$ begin
  begin perform 1 from public.inbox limit 1; raise exception 'T2 FAIL: anon can list inbox'; exception when insufficient_privilege then null; end;
  if exists (select 1 from public.ib_list('TESTCD01', array['reg','lfg']) j where j ->> 'kind' = 'reg') then raise exception 'T2 FAIL: private kind leaked'; end if; end $$;
-- T3 anonymous visitors cannot call admin functions
do $$ begin
  begin perform public.admin_users(); raise exception 'T3 FAIL: anon ran admin_users'; exception when insufficient_privilege then null; when raise_exception then if sqlerrm like 'T3%' then raise; end if; end;
  begin perform public.set_plan('00000000-0000-0000-0000-0000000000c1', 'pro'); raise exception 'T3 FAIL: anon ran set_plan'; exception when insufficient_privilege then null; when raise_exception then if sqlerrm like 'T3%' then raise; end if; end; end $$;
-- T4 a player cannot read payments, but can read the current tournament
select pg_temp.act('00000000-0000-0000-0000-00000000a002');
do $$ begin
  if exists (select 1 from public.club_kv where id = 'x') then raise exception 'T4 FAIL: player reads payments'; end if;
  if not exists (select 1 from public.club_kv where id = 'cur') then raise exception 'T4 FAIL: player cannot read cur'; end if; end $$;
-- T5 a player cannot read registrations or upgrade the club plan
do $$ begin
  if exists (select 1 from public.inbox where kind = 'reg') then raise exception 'T5 FAIL: player reads registrations'; end if;
  update public.clubs set plan = 'pro' where code = 'TESTCD01';
  if (select plan from public.clubs where code = 'TESTCD01') = 'pro' then raise exception 'T5 FAIL: player upgraded plan'; end if; end $$;
-- T6 a player cannot make himself admin or owner
do $$ begin
  begin perform public.admin_transfer_owner('00000000-0000-0000-0000-00000000a002'); raise exception 'T6 FAIL'; exception when raise_exception then if sqlerrm like 'T6%' then raise; end if; end;
  update public.members set role = 'owner' where user_id = '00000000-0000-0000-0000-00000000a002';
  if (select role from public.members where user_id = '00000000-0000-0000-0000-00000000a002') = 'owner' then raise exception 'T6 FAIL: self-promotion'; end if; end $$;
-- T7 a club owner (not platform admin) cannot upgrade his own plan or store a script as logo
select pg_temp.act('00000000-0000-0000-0000-00000000a001');
do $$ begin
  update public.clubs set plan = 'pro' where code = 'TESTCD01';
  if (select plan from public.clubs where code = 'TESTCD01') = 'pro' and not public.is_admin() then raise exception 'T7 FAIL: owner upgraded plan'; end if;
  begin update public.clubs set logo = 'x" onerror="alert(1)' where code = 'TESTCD01'; raise exception 'T7 FAIL: html logo accepted'; exception when raise_exception then if sqlerrm like 'T7%' then raise; end if; end; end $$;
-- T8 nobody can take over another club's public page
select pg_temp.act('00000000-0000-0000-0000-00000000a002');
do $$ begin
  begin insert into public.live (code, owner, data) values ('pub_TESTCD01', '00000000-0000-0000-0000-00000000a002', '{}'); raise exception 'T8 FAIL';
  exception when insufficient_privilege then null; when check_violation then null; when raise_exception then if sqlerrm like 'T8%' then raise; end if; end; end $$;
-- T9 rate limit: the 121st inbox entry for one code within a minute is refused
select pg_temp.act(null);
do $$ declare i int; begin
  for i in 1..120 loop insert into public.inbox (code, kind, data) values ('FLOODT01', 'su', '{}'); end loop;
  begin insert into public.inbox (code, kind, data) values ('FLOODT01', 'su', '{}'); raise exception 'T9 FAIL: no rate limit'; exception when raise_exception then if sqlerrm like 'T9%' then raise; end if; end; end $$;
rollback;
