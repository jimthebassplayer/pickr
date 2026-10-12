create table public.leagues (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  join_code text not null unique,
  current_week int not null default 5 check (current_week between 1 and 18),
  created_by uuid not null references auth.users (id),
  created_at timestamptz not null default now()
);

create table public.league_members (
  league_id uuid not null references public.leagues (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('admin', 'player')),
  display_name text not null,
  primary key (league_id, user_id)
);

create table public.picks (
  league_id uuid not null references public.leagues (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  week int not null check (week between 1 and 18),
  team text not null,
  submitted_at timestamptz not null default now(),
  primary key (league_id, user_id, week)
);

alter table public.leagues enable row level security;
alter table public.league_members enable row level security;
alter table public.picks enable row level security;

create or replace function public.is_league_member(target uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.league_members
    where league_id = target and user_id = auth.uid()
  );
$$;

create or replace function public.is_league_admin(target uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.league_members
    where league_id = target and user_id = auth.uid() and role = 'admin'
  );
$$;

create policy "members read their league"
  on public.leagues for select
  using (public.is_league_member(id));

create policy "members read the roster"
  on public.league_members for select
  using (public.is_league_member(league_id));

create policy "read own picks"
  on public.picks for select
  using (user_id = auth.uid());

create policy "admin reads every pick"
  on public.picks for select
  using (public.is_league_admin(league_id));

revoke insert, update, delete on public.leagues from anon, authenticated;
revoke insert, update, delete on public.league_members from anon, authenticated;
revoke insert, update, delete on public.picks from anon, authenticated;

create or replace function public.create_league(league_name text, your_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_id uuid;
  code text;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
  insert into public.leagues (name, join_code, created_by)
  values (league_name, code, auth.uid())
  returning id into new_id;
  insert into public.league_members (league_id, user_id, role, display_name)
  values (new_id, auth.uid(), 'admin', your_name);
  return new_id;
end;
$$;

create or replace function public.join_league(code text, your_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  found_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  select id into found_id
  from public.leagues
  where join_code = upper(trim(code));
  if found_id is null then
    raise exception 'No league with that code';
  end if;
  insert into public.league_members (league_id, user_id, role, display_name)
  values (found_id, auth.uid(), 'player', your_name);
  return found_id;
end;
$$;

create or replace function public.submit_pick(target uuid, pick_week int, pick_team text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  open_week int;
  earlier int;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  if not public.is_league_member(target) then
    raise exception 'Not in this league';
  end if;
  select current_week into open_week from public.leagues where id = target;
  if pick_week > open_week then
    raise exception 'That week is not open';
  end if;
  select count(*) into earlier
  from public.picks
  where league_id = target and user_id = auth.uid() and week < pick_week;
  if earlier <> pick_week - 1 then
    raise exception 'Earlier weeks are missing a pick';
  end if;
  if exists (
    select 1 from public.picks
    where league_id = target and user_id = auth.uid()
      and week < pick_week and team = pick_team
  ) then
    raise exception 'That team is already used';
  end if;
  insert into public.picks (league_id, user_id, week, team)
  values (target, auth.uid(), pick_week, pick_team)
  on conflict (league_id, user_id, week)
  do update set team = excluded.team, submitted_at = now();
  delete from public.picks
  where league_id = target and user_id = auth.uid()
    and week > pick_week and team = pick_team;
end;
$$;

grant execute on function public.create_league(text, text) to authenticated;
grant execute on function public.join_league(text, text) to authenticated;
grant execute on function public.submit_pick(uuid, int, text) to authenticated;

grant select on public.leagues to authenticated;
grant select on public.league_members to authenticated;
grant select on public.picks to authenticated;

revoke all on function public.create_league(text, text) from public, anon;
revoke all on function public.join_league(text, text) from public, anon;
revoke all on function public.submit_pick(uuid, int, text) from public, anon;
grant execute on function public.create_league(text, text) to authenticated;
grant execute on function public.join_league(text, text) to authenticated;
grant execute on function public.submit_pick(uuid, int, text) to authenticated;


