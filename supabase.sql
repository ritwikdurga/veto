-- Veto: run this once in Supabase > SQL Editor. Safe to run again.
-- The tables are closed to everyone. The site can only call the functions below,
-- and none of them ever returns who crossed out what.

create table if not exists public.rooms (
  code       text primary key,
  host       uuid not null,
  kind       text not null,
  opts       jsonb not null,
  closed     boolean not null default false,
  pick       int,
  next       text,
  created_at timestamptz not null default now()
);
alter table public.rooms add column if not exists size int not null default 50 check (size between 2 and 50);
create index if not exists rooms_created on public.rooms (created_at);

create table if not exists public.votes (
  code    text not null references public.rooms(code) on delete cascade,
  voter   uuid not null,
  crosses int[] not null,
  primary key (code, voter)
);
alter table public.votes add column if not exists needs text[] not null default '{}';

alter table public.rooms enable row level security;
alter table public.votes enable row level security;
revoke all on public.rooms, public.votes from public, anon, authenticated;

-- What one person is allowed to see of a decision.
create or replace function public.veto_state(p_code text, p_me uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare r public.rooms; n int; mine int[]; mine_needs text[]; hits int[]; low int; left_over jsonb; all_needs jsonb;
begin
  select * into r from public.rooms where code = p_code;
  if not found then raise exception 'gone'; end if;
  select count(*) into n from public.votes where code = p_code;
  select crosses, needs into mine, mine_needs from public.votes where code = p_code and voter = p_me;
  if r.closed then
    select array_agg((select count(*) from public.votes v where v.code = p_code and i = any(v.crosses))::int order by i)
      into hits from generate_series(0, jsonb_array_length(r.opts) - 1) i;
    select min(h) into low from unnest(hits) h;
    select jsonb_agg(o - 1 order by o) into left_over from unnest(hits) with ordinality t(h, o) where h = low;
    -- What someone needs, without saying who or how many.
    select jsonb_agg(distinct x) into all_needs from public.votes v, unnest(v.needs) x where v.code = p_code;
  end if;
  return jsonb_build_object(
    'kind', r.kind, 'opts', r.opts, 'n', n, 'size', r.size, 'closed', r.closed, 'mine', to_jsonb(mine), 'my_needs', to_jsonb(mine_needs), 'needs', all_needs,
    'host', r.host = p_me,
    -- The result shows when everyone has answered. Whoever made it can show it early; after two hours, any voter can.
    'can_close', n >= 2 and (r.host = p_me or (mine is not null and r.created_at < now() - interval '2 hours')),
    'left', left_over, 'low', low, 'pick', r.pick, 'next', r.next);
end $$;

drop function if exists public.veto_create(uuid,text,jsonb,text);
create or replace function public.veto_create(p_me uuid, p_kind text, p_opts jsonb, p_size int, p_from text default null) returns text
language plpgsql security definer set search_path = '' as $$
declare c text; r public.rooms;
begin
  if p_me is null or p_kind is null or p_kind not in ('eat','watch','do','trip','other')
     or p_opts is null or jsonb_typeof(p_opts) <> 'array'
     or p_size is null or p_size not between 2 and 50 then raise exception 'bad'; end if;
  if jsonb_array_length(p_opts) not between 2 and 20
     or exists (select 1 from jsonb_array_elements(p_opts) e
                where jsonb_typeof(e) <> 'string' or length(trim(e #>> '{}')) not between 1 and 60)
     then raise exception 'bad'; end if;
  delete from public.rooms where created_at < now() - interval '7 days';
  if (select count(*) from public.rooms where created_at > now() - interval '1 hour') >= 500 then raise exception 'busy'; end if;
  if p_from is not null then
    select * into r from public.rooms where code = p_from for update;
    if not found then raise exception 'gone'; end if;
    if r.next is not null then return r.next; end if;
    if not r.closed or not (r.host = p_me or exists (select 1 from public.votes where code = p_from and voter = p_me))
      then raise exception 'not yours'; end if;
  end if;
  c := substr(replace(gen_random_uuid()::text, '-', ''), 1, 12);
  insert into public.rooms (code, host, kind, opts, size) values (c, p_me, p_kind, p_opts, p_size);
  if p_from is not null then update public.rooms set next = c where code = p_from; end if;
  return c;
end $$;

drop function if exists public.veto_vote(text,uuid,int[]);
create or replace function public.veto_vote(p_code text, p_me uuid, p_crosses int[], p_needs text[] default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare r public.rooms; x int[]; y text[];
begin
  select * into r from public.rooms where code = p_code for update;
  if not found then raise exception 'gone'; end if;
  if r.closed then raise exception 'closed'; end if;
  if p_me is null then raise exception 'bad'; end if;
  select coalesce(array_agg(distinct i), '{}') into x from unnest(p_crosses) i
    where i >= 0 and i < jsonb_array_length(r.opts);
  select coalesce(array_agg(t), '{}') into y from (
    select distinct trim(u) t from unnest(p_needs) u where length(trim(u)) between 1 and 40 limit 6) d;
  if cardinality(x) >= jsonb_array_length(r.opts) then raise exception 'bad'; end if;
  if not exists (select 1 from public.votes where code = p_code and voter = p_me)
     and (select count(*) from public.votes where code = p_code) >= r.size then raise exception 'full'; end if;
  insert into public.votes (code, voter, crosses, needs) values (p_code, p_me, x, y)
    on conflict (code, voter) do update set crosses = excluded.crosses, needs = excluded.needs;
  if (select count(*) from public.votes where code = p_code) >= r.size then
    update public.rooms set closed = true where code = p_code;
  end if;
  return public.veto_state(p_code, p_me);
end $$;

create or replace function public.veto_close(p_code text, p_me uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.rooms where code = p_code for update;
  if (public.veto_state(p_code, p_me) ->> 'can_close')::boolean then
    update public.rooms set closed = true where code = p_code;
  end if;
  return public.veto_state(p_code, p_me);
end $$;

-- Chance picks once, on the server, so everyone sees the same answer.
create or replace function public.veto_pick(p_code text, p_me uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare s jsonb;
begin
  perform 1 from public.rooms where code = p_code for update;
  s := public.veto_state(p_code, p_me);
  if (s ->> 'closed')::boolean and s ->> 'pick' is null
     and ((s ->> 'host')::boolean or jsonb_typeof(s -> 'mine') = 'array') then
    update public.rooms set pick = (s -> 'left' ->> floor(random() * jsonb_array_length(s -> 'left'))::int)::int
      where code = p_code;
  end if;
  return public.veto_state(p_code, p_me);
end $$;

revoke execute on function public.veto_state(text,uuid), public.veto_create(uuid,text,jsonb,int,text),
  public.veto_vote(text,uuid,int[],text[]), public.veto_close(text,uuid), public.veto_pick(text,uuid) from public;
grant execute on function public.veto_state(text,uuid), public.veto_create(uuid,text,jsonb,int,text),
  public.veto_vote(text,uuid,int[],text[]), public.veto_close(text,uuid), public.veto_pick(text,uuid) to anon, authenticated;

-- Only the person who made a vote can delete it. Its answers go with it.
create or replace function public.veto_delete(p_code text, p_me uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.rooms where code = p_code and host = p_me;
  return found;
end $$;
revoke execute on function public.veto_delete(text,uuid) from public;
grant execute on function public.veto_delete(text,uuid) to anon, authenticated;

-- Tells open pages that something changed. It carries no votes, only "look again".
create or replace function public.veto_ping() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  begin
    perform realtime.send('{}'::jsonb, 'changed', 'veto-' || case when tg_op = 'DELETE' then old.code else new.code end, false);
  exception when others then null; -- a missed ping must never stop a vote
  end;
  return null;
end $$;
revoke execute on function public.veto_ping() from public, anon, authenticated;

drop trigger if exists votes_ping on public.votes;
create trigger votes_ping after insert or update on public.votes for each row execute function public.veto_ping();
drop trigger if exists rooms_ping on public.rooms;
create trigger rooms_ping after update or delete on public.rooms for each row execute function public.veto_ping();
