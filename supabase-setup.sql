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
