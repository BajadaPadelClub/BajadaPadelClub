-- X3 Padel Club Padel: run once in Supabase > SQL editor
create table if not exists public.kv (
  owner uuid not null default auth.uid() references auth.users on delete cascade,
  id text not null, data jsonb, updated_at timestamptz default now(),
  primary key (owner, id));
alter table public.kv enable row level security;
drop policy if exists "kv owner" on public.kv;
create policy "kv owner" on public.kv for all using (auth.uid() = owner) with check (auth.uid() = owner);
create table if not exists public.live (
  code text primary key,
  owner uuid not null default auth.uid() references auth.users on delete cascade,
  data jsonb, updated_at timestamptz default now());
alter table public.live enable row level security;
drop policy if exists "live read" on public.live;
drop policy if exists "live insert" on public.live;
drop policy if exists "live update" on public.live;
drop policy if exists "live delete" on public.live;
create policy "live read" on public.live for select using (true);
create policy "live insert" on public.live for insert with check (auth.uid() = owner);
create policy "live update" on public.live for update using (auth.uid() = owner) with check (auth.uid() = owner);
create policy "live delete" on public.live for delete using (auth.uid() = owner);
grant select on public.live to anon;
-- sign-ups and votes (anyone with the link can add)
create table if not exists public.inbox (
  id bigint generated always as identity primary key,
  code text not null, kind text not null, data jsonb, at timestamptz default now());
alter table public.inbox enable row level security;
drop policy if exists "inbox add" on public.inbox;
drop policy if exists "inbox read" on public.inbox;
create policy "inbox add" on public.inbox for insert with check (length(code) between 4 and 40 and kind in ('su', 'vote', 'score') and pg_column_size(data) < 2000);
-- score entries can only be read by the organizer who owns the live code
create policy "inbox read" on public.inbox for select using (kind <> 'score' or exists (select 1 from public.live l where l.code = inbox.code and l.owner = auth.uid()));
create index if not exists inbox_code on public.inbox (code, kind);
grant select, insert on public.inbox to anon, authenticated;
grant all on public.kv, public.live to authenticated;
-- ===== Club accounts (run once; safe to run again) =====
create table if not exists public.clubs (id uuid primary key default gen_random_uuid(), name text not null, owner uuid not null default auth.uid() references auth.users on delete cascade, code text unique not null, created_at timestamptz default now());
create table if not exists public.members (club_id uuid not null references public.clubs on delete cascade, user_id uuid not null references auth.users on delete cascade, email text, name text, role text not null default 'viewer' check (role in ('owner','creator','scorer','viewer')), status text not null default 'pending' check (status in ('pending','active')), fmts text[] default '{}', created_at timestamptz default now(), primary key (club_id, user_id));
create table if not exists public.club_kv (club_id uuid not null references public.clubs on delete cascade, id text not null, data jsonb, updated_at timestamptz default now(), updated_by uuid default auth.uid(), primary key (club_id, id));
create table if not exists public.club_scores (club_id uuid not null references public.clubs on delete cascade, tid text not null, mid text not null, data jsonb, by_name text, updated_at timestamptz default now(), updated_by uuid default auth.uid(), primary key (club_id, tid, mid));
create or replace function public.club_role(c uuid) returns text language sql stable security definer set search_path = public as $$ select role from public.members where club_id = c and user_id = auth.uid() and status = 'active' $$;
create or replace function public.stamp() returns trigger language plpgsql as $$ begin new.updated_at := now(); new.updated_by := auth.uid(); return new; end $$;
drop trigger if exists stamp_kv on public.club_kv; create trigger stamp_kv before insert or update on public.club_kv for each row execute function public.stamp();
drop trigger if exists stamp_sc on public.club_scores; create trigger stamp_sc before insert or update on public.club_scores for each row execute function public.stamp();
alter table public.clubs enable row level security; alter table public.members enable row level security; alter table public.club_kv enable row level security; alter table public.club_scores enable row level security;
drop policy if exists "clubs read" on public.clubs; create policy "clubs read" on public.clubs for select using (owner = auth.uid() or public.club_role(id) is not null);
drop policy if exists "clubs edit" on public.clubs; create policy "clubs edit" on public.clubs for update using (owner = auth.uid()) with check (owner = auth.uid());
drop policy if exists "members read" on public.members; create policy "members read" on public.members for select using (user_id = auth.uid() or public.club_role(club_id) = 'owner');
drop policy if exists "members edit" on public.members; create policy "members edit" on public.members for update using (public.club_role(club_id) = 'owner') with check (public.club_role(club_id) = 'owner');
drop policy if exists "members remove" on public.members; create policy "members remove" on public.members for delete using (public.club_role(club_id) = 'owner' or user_id = auth.uid());
drop policy if exists "club_kv read" on public.club_kv; create policy "club_kv read" on public.club_kv for select using (public.club_role(club_id) is not null);
drop policy if exists "club_kv add" on public.club_kv; create policy "club_kv add" on public.club_kv for insert with check (public.club_role(club_id) in ('owner','creator'));
drop policy if exists "club_kv change" on public.club_kv; create policy "club_kv change" on public.club_kv for update using (public.club_role(club_id) in ('owner','creator')) with check (public.club_role(club_id) in ('owner','creator'));
drop policy if exists "club_kv remove" on public.club_kv; create policy "club_kv remove" on public.club_kv for delete using (public.club_role(club_id) in ('owner','creator'));
drop policy if exists "scores read" on public.club_scores; create policy "scores read" on public.club_scores for select using (public.club_role(club_id) is not null);
drop policy if exists "scores add" on public.club_scores; create policy "scores add" on public.club_scores for insert with check (public.club_role(club_id) in ('owner','creator','scorer'));
drop policy if exists "scores change" on public.club_scores; create policy "scores change" on public.club_scores for update using (public.club_role(club_id) in ('owner','creator','scorer')) with check (public.club_role(club_id) in ('owner','creator','scorer'));
drop policy if exists "scores remove" on public.club_scores; create policy "scores remove" on public.club_scores for delete using (public.club_role(club_id) in ('owner','creator'));
create or replace function public.create_club(n text, nm text) returns json language plpgsql security definer set search_path = public as $$
declare cid uuid; cd text; begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  cd := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 8));
  insert into public.clubs (name, owner, code) values (left(coalesce(n, 'Club'), 60), auth.uid(), cd) returning id into cid;
  insert into public.members (club_id, user_id, email, name, role, status) values (cid, auth.uid(), auth.jwt() ->> 'email', left(coalesce(nm, ''), 40), 'owner', 'active');
  return json_build_object('id', cid, 'name', n, 'code', cd); end $$;
create or replace function public.join_club(c text, nm text) returns json language plpgsql security definer set search_path = public as $$
declare cl public.clubs; begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  select * into cl from public.clubs where code = upper(trim(c)); if not found then raise exception 'Invalid club code'; end if;
  insert into public.members (club_id, user_id, email, name, role, status) values (cl.id, auth.uid(), auth.jwt() ->> 'email', left(coalesce(nm, ''), 40), 'viewer', 'pending') on conflict (club_id, user_id) do nothing;
  return json_build_object('id', cl.id, 'name', cl.name); end $$;
revoke all on function public.create_club(text, text) from anon; revoke all on function public.join_club(text, text) from anon;
grant execute on function public.create_club(text, text), public.join_club(text, text), public.club_role(uuid) to authenticated;
grant select, insert, update, delete on public.clubs, public.members, public.club_kv, public.club_scores to authenticated;

