-- =============================================================================
-- League rules, global games, pick results, rebuys and a money ledger.
--
-- Builds on 20261012161943_bootstrap.sql. DRAFT: not yet applied anywhere.
--
-- Principles
--   * Every rule is a column on leagues with a default, so a league can change
--     it later (admin-only) and the app reads it instead of hard-coding it.
--   * Clients never write tables directly. All writes go through
--     security-definer functions that check membership/admin and the rules.
--   * Other members' picks become visible only once that pick's game has
--     kicked off (the pick is locked).
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. League rules
-- -----------------------------------------------------------------------------
alter table public.leagues
  add column season int not null default 2026,
  -- Survivor rule: a picked team that ties is a loss.
  add column tie_counts_as_loss boolean not null default true,
  -- How many times a member may buy back in after being knocked out.
  add column max_rebuys int not null default 1 check (max_rebuys >= 0),
  -- Last week in which a rebuy may be approved.
  add column last_rebuy_week int not null default 5
    check (last_rebuy_week between 0 and 18),
  add column entry_fee numeric(10, 2) not null default 0 check (entry_fee >= 0),
  add column rebuy_fee numeric(10, 2) not null default 0 check (rebuy_fee >= 0),
  -- Weekly lock rule. See week_lock_time() below.
  --   per_game          (default) each pick locks at its own game's kickoff
  --   before_first_game whole week locks at the week's first kickoff
  --   before_thursday   ... at the first Thursday kickoff
  --   before_saturday   ... at the first Saturday kickoff
  --   before_sunday     ... at the first Sunday kickoff (international included)
  --   before_sunday_us  ... at the first Sunday kickoff that is not international
  --   manual            an admin locks the week (lock_week); until then per_game
  add column lock_mode text not null default 'per_game'
    check (lock_mode in ('per_game', 'before_first_game', 'before_thursday',
                         'before_saturday', 'before_sunday', 'before_sunday_us',
                         'manual')),
  -- What happens when every remaining alive player is knocked out in the
  -- same week (a wipeout). See member_status().
  --   split          (default) they all go out and share the win
  --   revive         they all survive that week, no charge
  --   admin_decides  an admin picks split or revive per week (resolve_wipeout)
  add column wipeout_rule text not null default 'split'
    check (wipeout_rule in ('split', 'revive', 'admin_decides')),
  -- First week this league plays. Missed weeks before it are not losses.
  add column first_week int not null default 1 check (first_week between 1 and 18),
  -- When the league starts (null = not set). After this, joining is closed.
  add column lock_at timestamptz,
  -- Set by an admin (or when lock_at passes) to freeze the roster/rules.
  add column locked_at timestamptz;

comment on column public.leagues.tie_counts_as_loss is
  'When true a tied pick counts as a loss.';
comment on column public.leagues.lock_mode is
  'per_game (default), before_first_game, before_thursday, before_saturday, before_sunday, before_sunday_us, or manual. A pick also always locks at its own kickoff.';
comment on column public.leagues.lock_at is
  'League start. Joining closes after this time.';
comment on column public.leagues.locked_at is
  'When the league was locked (roster frozen). Null while open.';


-- -----------------------------------------------------------------------------
-- 2. Global games (shared by every league). Written by the service role only
--    (a weekly import job), read by any signed-in user.
-- -----------------------------------------------------------------------------
create table public.games (
  id bigint generated always as identity primary key,
  season int not null,
  week int not null check (week between 1 and 18),
  away text not null,
  home text not null,
  kickoff timestamptz not null,
  away_score int check (away_score >= 0),
  home_score int check (home_score >= 0),
  -- Spread from the away team's side; negative = away favored. Null = no line.
  spread numeric(4, 1),
  spread_source text,
  spread_updated_at timestamptz,
  site_note text,
  -- Played outside the US (London, Germany, Brazil...). before_sunday_us skips these.
  is_international boolean not null default false,
  updated_at timestamptz not null default now(),
  check (away <> home),
  -- Scores are both set or both blank.
  check ((away_score is null) = (home_score is null)),
  unique (season, week, away),
  unique (season, week, home)
);

create index games_season_week_idx on public.games (season, week);

alter table public.games enable row level security;

create policy "signed-in users read games"
  on public.games for select
  to authenticated
  using (true);

revoke insert, update, delete on public.games from anon, authenticated;
grant select on public.games to authenticated;
-- service_role bypasses RLS and keeps its default grants for writes.


-- -----------------------------------------------------------------------------
-- 3. Picks: admin override + lookup index
-- -----------------------------------------------------------------------------
alter table public.picks
  -- Admin override of the computed result (e.g. a scoring dispute).
  add column result_override text check (result_override in ('win', 'loss', 'tie')),
  add column override_by uuid references auth.users (id),
  add column override_note text,
  add column override_at timestamptz;

-- Supports the per-week aggregate and "team already used" checks.
create index picks_league_week_team_idx on public.picks (league_id, week, team);
create index picks_league_user_team_idx on public.picks (league_id, user_id, team);

-- Admin decisions for wipeouts when wipeout_rule = 'admin_decides'.
create table public.wipeout_resolutions (
  league_id uuid not null references public.leagues (id) on delete cascade,
  week int not null check (week between 1 and 18),
  choice text not null check (choice in ('split', 'revive')),
  resolved_by uuid not null references auth.users (id),
  resolved_at timestamptz not null default now(),
  primary key (league_id, week)
);

alter table public.wipeout_resolutions enable row level security;

create policy "members read wipeout resolutions"
  on public.wipeout_resolutions for select
  using (public.is_league_member(league_id));

revoke insert, update, delete on public.wipeout_resolutions from anon, authenticated;
grant select on public.wipeout_resolutions to authenticated;

-- Manual week locks (lock_mode = 'manual'). Admin-set via lock_week().
create table public.week_locks (
  league_id uuid not null references public.leagues (id) on delete cascade,
  week int not null check (week between 1 and 18),
  locked_at timestamptz not null,
  locked_by uuid not null references auth.users (id),
  primary key (league_id, week)
);

alter table public.week_locks enable row level security;

create policy "members read week locks"
  on public.week_locks for select
  using (public.is_league_member(league_id));

revoke insert, update, delete on public.week_locks from anon, authenticated;
grant select on public.week_locks to authenticated;


-- -----------------------------------------------------------------------------
-- 4. Helpers
-- -----------------------------------------------------------------------------

-- The game a team plays in a league's season and week (null if on bye).
create or replace function public.game_for(target uuid, pick_week int, pick_team text)
returns public.games
language sql
stable
security definer
set search_path = public
as $$
  select g.*
  from public.games g
  join public.leagues l on l.id = target and g.season = l.season
  where g.week = pick_week and pick_team in (g.away, g.home)
  limit 1;
$$;

-- League-wide lock time for a week, or null when there is none (per_game, or
-- manual with no lock set). Days are judged in US Eastern time.
--
-- Anchors run Thu -> Sat -> Sun -> Mon. If the anchor day has no games, the
-- lock falls to the first kickoff on a later day (no Saturday -> Sunday).
-- "Later" is measured from the week's first game day, so a Wednesday opener
-- still counts as the start of the week.
create or replace function public.week_lock_time(target uuid, lock_week int)
returns timestamptz
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  l public.leagues;
  start_day date;
  anchor_dow int;   -- isodow: Mon 1 ... Thu 4, Sat 6, Sun 7
  anchor_day date;
begin
  select * into l from public.leagues where id = target;
  if l.id is null or l.lock_mode = 'per_game' then
    return null;
  end if;
  if l.lock_mode = 'manual' then
    return (select w.locked_at from public.week_locks w
            where w.league_id = target and w.week = lock_week);
  end if;

  select min((g.kickoff at time zone 'America/New_York')::date) into start_day
  from public.games g where g.season = l.season and g.week = lock_week;
  if start_day is null then
    return null;
  end if;

  if l.lock_mode = 'before_first_game' then
    return (select min(g.kickoff) from public.games g
            where g.season = l.season and g.week = lock_week);
  end if;

  anchor_dow := case l.lock_mode
    when 'before_thursday' then 4
    when 'before_saturday' then 6
    else 7 end;
  -- First date on/after the week's first game day that falls on the anchor.
  anchor_day := start_day
    + ((anchor_dow - extract(isodow from start_day)::int + 7) % 7);

  return (
    select min(g.kickoff) from public.games g
    where g.season = l.season and g.week = lock_week
      and (g.kickoff at time zone 'America/New_York')::date >= anchor_day
      -- before_sunday_us skips international games on the anchor day only.
      and not (l.lock_mode = 'before_sunday_us' and g.is_international
               and (g.kickoff at time zone 'America/New_York')::date = anchor_day));
end;
$$;

-- Last kickoff of a week (Monday night, usually).
create or replace function public.week_last_kickoff(target uuid, lock_week int)
returns timestamptz
language sql
stable
security definer
set search_path = public
as $$
  select max(g.kickoff)
  from public.games g join public.leagues l on l.id = target and g.season = l.season
  where g.week = lock_week;
$$;

-- When a member with no pick for the week is counted as missing (a loss):
-- the league-wide lock if there is one, else the week's last kickoff.
create or replace function public.week_pick_deadline(target uuid, lock_week int)
returns timestamptz
language sql
stable
security definer
set search_path = public
as $$
  select least(public.week_lock_time(target, lock_week),
               public.week_last_kickoff(target, lock_week));
$$;

-- When a pick locks: its own game's kickoff, or the league-wide week lock if
-- earlier. (least() ignores a null week lock.)
create or replace function public.pick_lock_time(target uuid, pick_week int, pick_team text)
returns timestamptz
language sql
stable
security definer
set search_path = public
as $$
  select least((public.game_for(target, pick_week, pick_team)).kickoff,
               public.week_lock_time(target, pick_week));
$$;

create or replace function public.pick_is_locked(target uuid, pick_week int, pick_team text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.pick_lock_time(target, pick_week, pick_team) <= now(), false);
$$;

-- Computed result of one pick: 'pending' | 'win' | 'loss' | 'tie'.
-- A tie becomes 'loss' when the league's tie_counts_as_loss is on.
-- An admin override wins over everything.
create or replace function public.pick_result(
  target uuid, pick_week int, pick_team text, override text default null)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select case
    when override is not null then override
    when g.id is null or g.away_score is null then 'pending'
    when g.away_score = g.home_score then
      case when l.tie_counts_as_loss then 'loss' else 'tie' end
    when (pick_team = g.away) = (g.away_score > g.home_score) then 'win'
    else 'loss'
  end
  from public.leagues l
  left join public.games g
    on g.season = l.season and g.week = pick_week and pick_team in (g.away, g.home)
  where l.id = target;
$$;


-- -----------------------------------------------------------------------------
-- 5. Picks visibility: everyone, admins included, sees others' picks only
--    once locked. Your own picks stay readable ("read own picks").
-- -----------------------------------------------------------------------------
-- Admins no longer read unlocked picks (they play blind like everyone else).
drop policy "admin reads every pick" on public.picks;

create policy "members read locked picks"
  on public.picks for select
  using (
    public.is_league_member(league_id)
    and public.pick_is_locked(league_id, week, team)
  );

-- Picks with their result. security_invoker = the caller's RLS on picks
-- applies, so this shows only what the caller may see.
create view public.pick_results
with (security_invoker = true)
as
select
  p.league_id,
  p.user_id,
  p.week,
  p.team,
  p.submitted_at,
  public.pick_result(p.league_id, p.week, p.team, p.result_override) as result,
  p.result_override is not null as overridden
from public.picks p;

grant select on public.pick_results to authenticated;


-- -----------------------------------------------------------------------------
-- 6. Rebuys
-- -----------------------------------------------------------------------------
create table public.rebuys (
  id bigint generated always as identity primary key,
  league_id uuid not null references public.leagues (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  -- Week the member re-enters for.
  week int not null check (week between 1 and 18),
  approved_by uuid not null references auth.users (id),
  approved_at timestamptz not null default now(),
  paid boolean not null default false,
  unique (league_id, user_id, week)
);

alter table public.rebuys enable row level security;

create policy "read own rebuys"
  on public.rebuys for select
  using (user_id = auth.uid());

create policy "admin reads every rebuy"
  on public.rebuys for select
  using (public.is_league_admin(league_id));

revoke insert, update, delete on public.rebuys from anon, authenticated;
grant select on public.rebuys to authenticated;

-- Tiered rebuy prices: the member's 1st, 2nd... rebuy. A missing tier falls
-- back to leagues.rebuy_fee. Members can read the prices.
create table public.league_rebuy_prices (
  league_id uuid not null references public.leagues (id) on delete cascade,
  rebuy_number int not null check (rebuy_number >= 1),
  price numeric(10, 2) not null check (price >= 0),
  primary key (league_id, rebuy_number)
);

alter table public.league_rebuy_prices enable row level security;

create policy "members read rebuy prices"
  on public.league_rebuy_prices for select
  using (public.is_league_member(league_id));

revoke insert, update, delete on public.league_rebuy_prices from anon, authenticated;
grant select on public.league_rebuy_prices to authenticated;


-- -----------------------------------------------------------------------------
-- 7. Money ledger. One row per money event. Positive amount = money in
--    (entry, rebuy); payout is money out. Admins record everything.
-- -----------------------------------------------------------------------------
create table public.money_ledger (
  id bigint generated always as identity primary key,
  league_id uuid not null references public.leagues (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null check (kind in ('entry', 'rebuy', 'payout', 'adjustment')),
  amount numeric(10, 2) not null,
  paid boolean not null default false,
  rebuy_id bigint references public.rebuys (id) on delete set null,
  recorded_by uuid not null references auth.users (id),
  note text,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);

create index money_ledger_league_idx on public.money_ledger (league_id, user_id);

alter table public.money_ledger enable row level security;

create policy "read own ledger rows"
  on public.money_ledger for select
  using (user_id = auth.uid());

create policy "admin reads the ledger"
  on public.money_ledger for select
  using (public.is_league_admin(league_id));

revoke insert, update, delete on public.money_ledger from anon, authenticated;
grant select on public.money_ledger to authenticated;


-- -----------------------------------------------------------------------------
-- 8. Member status (computed, not stored): lives used, alive/out, wipeouts.
--    Walks weeks in order for the whole league at once:
--    * A member starts with 1 life; each approved rebuy adds a life from its
--      week on. Weeks spent out are skipped.
--    * While alive, a lost pick or a missed week (no pick once
--      week_pick_deadline has passed) uses a life.
--    * Wipeout: 2+ members are alive going into a week, every one of them
--      loses it, and every one would be out. Then wipeout_rule applies:
--        split   -> losses stand; all of them are flagged co_winner
--        revive  -> that week's losses are ignored for them (no charge)
--        admin_decides -> uses wipeout_resolutions for the week; until an
--                   admin resolves it they stay alive, wipeout_pending = true
--    Pending games are not losses, so a wipeout is only decided once every
--    alive member's result for the week is final.
-- -----------------------------------------------------------------------------
create or replace function public.member_status(target uuid)
returns table (
  user_id uuid,
  display_name text,
  role text,
  losses int,
  missed int,
  rebuys int,
  lives_used int,
  alive boolean,
  co_winner boolean,
  wipeout_week int,
  wipeout_pending boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  l public.leagues;
  uids uuid[];
  names text[];
  roles text[];
  used int[];
  lost int[];
  miss int[];
  bought int[];
  cowin boolean[];
  wweek int[];
  pending boolean[];
  wk_loss boolean[];
  wk_miss boolean[];
  alive_n int;
  loser_n int;
  all_out boolean;
  rule text;
  n int;
  i int;
  w int;
  pick public.picks;
  deadline timestamptz;
begin
  if not public.is_league_member(target) then
    return;
  end if;
  select * into l from public.leagues where id = target;
  select array_agg(lm.user_id order by lm.display_name),
         array_agg(lm.display_name order by lm.display_name),
         array_agg(lm.role order by lm.display_name)
    into uids, names, roles
  from public.league_members lm where lm.league_id = target;
  n := coalesce(array_length(uids, 1), 0);
  if n = 0 then
    return;
  end if;
  used := array_fill(0, array[n]); lost := used; miss := used; bought := used;
  wweek := array_fill(null::int, array[n]);
  cowin := array_fill(false, array[n]); pending := cowin;

  for w in l.first_week .. 18 loop
    alive_n := 0; loser_n := 0; all_out := true;
    wk_loss := array_fill(false, array[n]); wk_miss := wk_loss;
    deadline := public.week_pick_deadline(target, w);
    for i in 1 .. n loop
      bought[i] := (select count(*) from public.rebuys r
                    where r.league_id = target and r.user_id = uids[i] and r.week <= w);
      continue when used[i] >= 1 + bought[i];          -- out this week
      alive_n := alive_n + 1;
      select * into pick from public.picks p
      where p.league_id = target and p.user_id = uids[i] and p.week = w;
      if pick.week is not null then
        wk_loss[i] := public.pick_result(target, w, pick.team, pick.result_override) = 'loss';
      else
        wk_miss[i] := deadline is not null and deadline <= now();
        wk_loss[i] := wk_miss[i];
      end if;
      if wk_loss[i] then
        loser_n := loser_n + 1;
        all_out := all_out and used[i] + 1 >= 1 + bought[i];
      end if;
    end loop;

    rule := null;
    if alive_n >= 2 and loser_n = alive_n and all_out then
      rule := l.wipeout_rule;
      if rule = 'admin_decides' then
        select wr.choice into rule from public.wipeout_resolutions wr
        where wr.league_id = target and wr.week = w;
        rule := coalesce(rule, 'unresolved');
      end if;
    end if;

    for i in 1 .. n loop
      continue when not wk_loss[i];
      if rule is null or rule = 'split' then
        used[i] := used[i] + 1;
        if wk_miss[i] then miss[i] := miss[i] + 1; else lost[i] := lost[i] + 1; end if;
      end if;
      if rule is not null then
        wweek[i] := w;
        cowin[i] := rule = 'split';
        pending[i] := rule = 'unresolved';
      end if;
    end loop;
  end loop;

  for i in 1 .. n loop
    user_id := uids[i];
    display_name := names[i];
    role := roles[i];
    losses := lost[i];
    missed := miss[i];
    rebuys := bought[i];
    lives_used := used[i];
    alive := used[i] < 1 + bought[i];
    co_winner := cowin[i];
    wipeout_week := wweek[i];
    wipeout_pending := pending[i];
    return next;
  end loop;
end;
$$;


-- -----------------------------------------------------------------------------
-- 9. Locked-week aggregates for the "who picked what" screen
-- -----------------------------------------------------------------------------

-- Per team: how many members picked it this week. Only locked picks count.
create or replace function public.week_pick_counts(target uuid, pick_week int)
returns table (team text, picks int)
language sql
stable
security definer
set search_path = public
as $$
  select p.team, count(*)::int
  from public.picks p
  where p.league_id = target
    and p.week = pick_week
    and public.is_league_member(target)
    and public.pick_is_locked(target, pick_week, p.team)
  group by p.team
  order by count(*) desc, p.team;
$$;

-- Display names for one team in one week (tap-for-detail). Locked picks only.
create or replace function public.week_pick_players(
  target uuid, pick_week int, pick_team text)
returns table (user_id uuid, display_name text, result text)
language sql
stable
security definer
set search_path = public
as $$
  select m.user_id, m.display_name,
         public.pick_result(p.league_id, p.week, p.team, p.result_override)
  from public.picks p
  join public.league_members m
    on m.league_id = p.league_id and m.user_id = p.user_id
  where p.league_id = target
    and p.week = pick_week
    and p.team = pick_team
    and public.is_league_member(target)
    and public.pick_is_locked(target, pick_week, pick_team)
  order by m.display_name;
$$;


-- -----------------------------------------------------------------------------
-- 10. submit_pick (replaced)
--     * no longer requires earlier weeks (a missed week is a loss instead)
--     * rejects a pick or change once that pick has locked
--     * rejects a team used in any other week (no more silent deletes)
--     * rejects members who are out
-- -----------------------------------------------------------------------------
create or replace function public.submit_pick(target uuid, pick_week int, pick_team text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  open_week int;
  existing text;
  is_alive boolean;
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

  select s.alive into is_alive
  from public.member_status(target) s
  where s.user_id = auth.uid();
  if not coalesce(is_alive, false) then
    raise exception 'You are out. Ask an admin about a rebuy';
  end if;

  if (public.game_for(target, pick_week, pick_team)).id is null then
    raise exception 'That team has no game this week';
  end if;
  -- New team: its game must not have kicked off and the week must not be
  -- locked league-wide. Monday games stay pickable until they start.
  if public.pick_is_locked(target, pick_week, pick_team) then
    raise exception 'That pick is locked (game started or week locked)';
  end if;

  -- Changing a pick is blocked once the current pick has locked.
  select team into existing
  from public.picks
  where league_id = target and user_id = auth.uid() and week = pick_week;
  if existing is not null and public.pick_is_locked(target, pick_week, existing) then
    raise exception 'Your pick for this week is locked';
  end if;

  if exists (
    select 1 from public.picks
    where league_id = target and user_id = auth.uid()
      and week <> pick_week and team = pick_team
  ) then
    raise exception 'That team is already used in another week';
  end if;

  insert into public.picks (league_id, user_id, week, team)
  values (target, auth.uid(), pick_week, pick_team)
  on conflict (league_id, user_id, week)
  do update set team = excluded.team, submitted_at = now(),
                result_override = null, override_by = null,
                override_note = null, override_at = null;
end;
$$;


-- -----------------------------------------------------------------------------
-- 11. join_league (replaced): closed once the league is locked/started
-- -----------------------------------------------------------------------------
create or replace function public.join_league(code text, your_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  found public.leagues;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  select * into found from public.leagues where join_code = upper(trim(code));
  if found.id is null then
    raise exception 'No league with that code';
  end if;
  if found.locked_at is not null or (found.lock_at is not null and found.lock_at <= now()) then
    raise exception 'This league is closed to new members';
  end if;
  insert into public.league_members (league_id, user_id, role, display_name)
  values (found.id, auth.uid(), 'player', your_name);
  return found.id;
end;
$$;


-- -----------------------------------------------------------------------------
-- 12. Admin-only functions
-- -----------------------------------------------------------------------------
create or replace function public.require_league_admin(target uuid)
returns void
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if auth.uid() is null or not public.is_league_admin(target) then
    raise exception 'Admins only';
  end if;
end;
$$;

-- Update rules. Pass null to leave a value unchanged.
create or replace function public.update_league_rules(
  target uuid,
  new_tie_counts_as_loss boolean default null,
  new_max_rebuys int default null,
  new_last_rebuy_week int default null,
  new_entry_fee numeric default null,
  new_rebuy_fee numeric default null,
  new_lock_mode text default null,
  new_first_week int default null,
  new_wipeout_rule text default null,
  new_lock_at timestamptz default null,
  lock_now boolean default null,
  new_current_week int default null)
returns public.leagues
language plpgsql
security definer
set search_path = public
as $$
declare
  result public.leagues;
begin
  perform public.require_league_admin(target);
  update public.leagues set
    tie_counts_as_loss = coalesce(new_tie_counts_as_loss, tie_counts_as_loss),
    max_rebuys = coalesce(new_max_rebuys, max_rebuys),
    last_rebuy_week = coalesce(new_last_rebuy_week, last_rebuy_week),
    entry_fee = coalesce(new_entry_fee, entry_fee),
    rebuy_fee = coalesce(new_rebuy_fee, rebuy_fee),
    lock_mode = coalesce(new_lock_mode, lock_mode),
    first_week = coalesce(new_first_week, first_week),
    wipeout_rule = coalesce(new_wipeout_rule, wipeout_rule),
    lock_at = coalesce(new_lock_at, lock_at),
    locked_at = case
      when lock_now is true then coalesce(locked_at, now())
      when lock_now is false then null
      else locked_at end,
    current_week = coalesce(new_current_week, current_week)
  where id = target
  returning * into result;
  return result;
end;
$$;

-- Record a money event (entry, rebuy, payout, adjustment).
create or replace function public.record_payment(
  target uuid, member uuid, payment_kind text, payment_amount numeric,
  is_paid boolean default true, payment_note text default null)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  new_id bigint;
begin
  perform public.require_league_admin(target);
  if not exists (select 1 from public.league_members
                 where league_id = target and user_id = member) then
    raise exception 'Not a member of this league';
  end if;
  insert into public.money_ledger
    (league_id, user_id, kind, amount, paid, recorded_by, note, paid_at)
  values
    (target, member, payment_kind, payment_amount, is_paid, auth.uid(),
     payment_note, case when is_paid then now() end)
  returning id into new_id;
  return new_id;
end;
$$;

-- Mark an existing ledger row paid/unpaid (keeps a linked rebuy in sync).
create or replace function public.set_payment_paid(entry_id bigint, is_paid boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  entry public.money_ledger;
begin
  select * into entry from public.money_ledger where id = entry_id;
  if entry.id is null then
    raise exception 'No such ledger entry';
  end if;
  perform public.require_league_admin(entry.league_id);
  update public.money_ledger
  set paid = is_paid, paid_at = case when is_paid then now() end
  where id = entry_id;
  if entry.rebuy_id is not null then
    update public.rebuys set paid = is_paid where id = entry.rebuy_id;
  end if;
end;
$$;

-- Approve a rebuy for a member who is out. Enforces max_rebuys and
-- last_rebuy_week, and adds a rebuy row to the ledger at rebuy_fee.
create or replace function public.approve_rebuy(
  target uuid, member uuid, rebuy_week int, is_paid boolean default false)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  league public.leagues;
  used int;
  status_alive boolean;
  new_id bigint;
  price numeric(10, 2);
begin
  perform public.require_league_admin(target);
  select * into league from public.leagues where id = target;
  if rebuy_week > league.last_rebuy_week then
    raise exception 'Rebuys closed after week %', league.last_rebuy_week;
  end if;
  select count(*) into used from public.rebuys
  where league_id = target and user_id = member;
  if used >= league.max_rebuys then
    raise exception 'Member already used % rebuy(s)', league.max_rebuys;
  end if;
  select s.alive into status_alive
  from public.member_status(target) s where s.user_id = member;
  if status_alive is null then
    raise exception 'Not a member of this league';
  end if;
  if status_alive then
    raise exception 'Member is still alive';
  end if;
  -- Price of this member's nth rebuy, or the flat rebuy_fee.
  select coalesce(
    (select t.price from public.league_rebuy_prices t
     where t.league_id = target and t.rebuy_number = used + 1),
    league.rebuy_fee) into price;
  insert into public.rebuys (league_id, user_id, week, approved_by, paid)
  values (target, member, rebuy_week, auth.uid(), is_paid)
  returning id into new_id;
  insert into public.money_ledger
    (league_id, user_id, kind, amount, paid, rebuy_id, recorded_by, note, paid_at)
  values
    (target, member, 'rebuy', price, is_paid, new_id, auth.uid(),
     'Rebuy #' || (used + 1) || ' for week ' || rebuy_week,
     case when is_paid then now() end);
  return new_id;
end;
$$;

-- Override (or clear, with null) a pick's result.
create or replace function public.override_pick_result(
  target uuid, member uuid, pick_week int, new_result text, note text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  -- Only locked picks can be overridden (no peeking at or touching open picks).
  if not exists (
    select 1 from public.picks p
    where p.league_id = target and p.user_id = member and p.week = pick_week
      and public.pick_is_locked(target, pick_week, p.team)) then
    raise exception 'No locked pick for that member and week';
  end if;
  update public.picks set
    result_override = new_result,
    override_by = case when new_result is null then null else auth.uid() end,
    override_note = note,
    override_at = case when new_result is null then null else now() end
  where league_id = target and user_id = member and week = pick_week;
  if not found then
    raise exception 'No pick for that member and week';
  end if;
end;
$$;

-- Remove a member and their picks and rebuys. Ledger rows are kept for
-- money history.
create or replace function public.remove_member(target uuid, member uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  if (select role from public.league_members
      where league_id = target and user_id = member) = 'admin'
     and (select count(*) from public.league_members
          where league_id = target and role = 'admin') <= 1 then
    raise exception 'A league needs at least one admin';
  end if;
  delete from public.picks where league_id = target and user_id = member;
  delete from public.rebuys where league_id = target and user_id = member;
  delete from public.league_members where league_id = target and user_id = member;
  if not found then
    raise exception 'Not a member of this league';
  end if;
end;
$$;

create or replace function public.set_member_role(target uuid, member uuid, new_role text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  if new_role not in ('admin', 'player') then
    raise exception 'Role must be admin or player';
  end if;
  if new_role = 'player'
     and (select role from public.league_members
          where league_id = target and user_id = member) = 'admin'
     and (select count(*) from public.league_members
          where league_id = target and role = 'admin') <= 1 then
    raise exception 'A league needs at least one admin';
  end if;
  update public.league_members set role = new_role
  where league_id = target and user_id = member;
  if not found then
    raise exception 'Not a member of this league';
  end if;
end;
$$;


-- Manual mode: lock a week now (or at a set time). Null clears the lock.
create or replace function public.lock_week(
  target uuid, lock_week int, lock_time timestamptz default now())
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  if lock_time is null then
    delete from public.week_locks where league_id = target and week = lock_week;
  else
    insert into public.week_locks (league_id, week, locked_at, locked_by)
    values (target, lock_week, lock_time, auth.uid())
    on conflict (league_id, week)
    do update set locked_at = excluded.locked_at, locked_by = excluded.locked_by;
  end if;
end;
$$;


-- Resolve a wipeout week when wipeout_rule = 'admin_decides' (null clears).
create or replace function public.resolve_wipeout(
  target uuid, wipeout_week int, choice text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  if choice is null then
    delete from public.wipeout_resolutions where league_id = target and week = wipeout_week;
  else
    insert into public.wipeout_resolutions (league_id, week, choice, resolved_by)
    values (target, wipeout_week, choice, auth.uid())
    on conflict (league_id, week)
    do update set choice = excluded.choice, resolved_by = excluded.resolved_by,
                  resolved_at = now();
  end if;
end;
$$;

-- Who has entered a pick this week, without the team (admins only).
create or replace function public.week_pick_status(target uuid, status_week int)
returns table (user_id uuid, display_name text, has_picked boolean,
               picked_at timestamptz)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  return query
  select m.user_id, m.display_name, p.user_id is not null, p.submitted_at
  from public.league_members m
  left join public.picks p
    on p.league_id = m.league_id and p.user_id = m.user_id and p.week = status_week
  where m.league_id = target
  order by m.display_name;
end;
$$;

-- Set (or with null, remove) the price of the nth rebuy.
create or replace function public.set_rebuy_price(
  target uuid, nth int, new_price numeric)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.require_league_admin(target);
  if new_price is null then
    delete from public.league_rebuy_prices
    where league_id = target and rebuy_number = nth;
  else
    insert into public.league_rebuy_prices (league_id, rebuy_number, price)
    values (target, nth, new_price)
    on conflict (league_id, rebuy_number) do update set price = excluded.price;
  end if;
end;
$$;


-- -----------------------------------------------------------------------------
-- 13. Prize pool (any member). Amounts in the ledger are positive; kind says
--     the direction. "recorded" counts every row; "collected"/"paid_out"
--     count only rows marked paid. Payouts are shown, not subtracted.
-- -----------------------------------------------------------------------------
create or replace function public.prize_pool(target uuid)
returns table (
  entry_recorded numeric, rebuy_recorded numeric, pool_recorded numeric,
  entry_collected numeric, rebuy_collected numeric, pool_collected numeric,
  payouts_recorded numeric, payouts_paid numeric, adjustments numeric)
language sql
stable
security definer
set search_path = public
as $$
  select
    coalesce(sum(amount) filter (where kind = 'entry'), 0),
    coalesce(sum(amount) filter (where kind = 'rebuy'), 0),
    coalesce(sum(amount) filter (where kind in ('entry', 'rebuy')), 0),
    coalesce(sum(amount) filter (where kind = 'entry' and paid), 0),
    coalesce(sum(amount) filter (where kind = 'rebuy' and paid), 0),
    coalesce(sum(amount) filter (where kind in ('entry', 'rebuy') and paid), 0),
    coalesce(sum(amount) filter (where kind = 'payout'), 0),
    coalesce(sum(amount) filter (where kind = 'payout' and paid), 0),
    coalesce(sum(amount) filter (where kind = 'adjustment'), 0)
  from public.money_ledger
  where league_id = target and public.is_league_member(target);
$$;


-- -----------------------------------------------------------------------------
-- 14. Push reminder groundwork (sending is not built yet).
-- -----------------------------------------------------------------------------
create table public.device_tokens (
  token text primary key,                  -- FCM registration token
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null check (platform in ('ios', 'android', 'web')),
  updated_at timestamptz not null default now()
);

create index device_tokens_user_idx on public.device_tokens (user_id);

-- No row = defaults (reminders on, 24h and 1h before the pick deadline).
create table public.notification_prefs (
  user_id uuid primary key references auth.users (id) on delete cascade,
  pick_reminders boolean not null default true,
  reminder_minutes int[] not null default '{1440, 60}',
  updated_at timestamptz not null default now()
);

alter table public.device_tokens enable row level security;
alter table public.notification_prefs enable row level security;

create policy "read own device tokens"
  on public.device_tokens for select using (user_id = auth.uid());
create policy "read own notification prefs"
  on public.notification_prefs for select using (user_id = auth.uid());

revoke insert, update, delete on public.device_tokens from anon, authenticated;
revoke insert, update, delete on public.notification_prefs from anon, authenticated;
grant select on public.device_tokens to authenticated;
grant select on public.notification_prefs to authenticated;

-- Register this device. A token moves to the signed-in user if reused.
create or replace function public.register_device_token(device_token text, device_platform text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  insert into public.device_tokens (token, user_id, platform)
  values (device_token, auth.uid(), device_platform)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end;
$$;

create or replace function public.unregister_device_token(device_token text)
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.device_tokens where token = device_token and user_id = auth.uid();
$$;

create or replace function public.set_notification_prefs(
  reminders boolean, minutes_before int[] default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  insert into public.notification_prefs (user_id, pick_reminders, reminder_minutes)
  values (auth.uid(), reminders, coalesce(minutes_before, '{1440, 60}'))
  on conflict (user_id) do update
    set pick_reminders = excluded.pick_reminders,
        reminder_minutes = coalesce(minutes_before, notification_prefs.reminder_minutes),
        updated_at = now();
end;
$$;


-- -----------------------------------------------------------------------------
-- 15. Function grants: nothing to anon/public; signed-in users call the API.
--     Internal helpers are not granted (only used inside definer functions
--     and RLS), except pick_is_locked/pick_result which RLS and the
--     security_invoker view evaluate as the caller.
-- -----------------------------------------------------------------------------
revoke all on function public.game_for(uuid, int, text) from public, anon, authenticated;
revoke all on function public.pick_lock_time(uuid, int, text) from public, anon, authenticated;
revoke all on function public.require_league_admin(uuid) from public, anon, authenticated;
revoke all on function public.week_last_kickoff(uuid, int) from public, anon, authenticated;
revoke all on function public.week_lock_time(uuid, int) from public, anon;
revoke all on function public.week_pick_deadline(uuid, int) from public, anon;
revoke all on function public.lock_week(uuid, int, timestamptz) from public, anon;
grant execute on function public.week_lock_time(uuid, int) to authenticated;
grant execute on function public.week_pick_deadline(uuid, int) to authenticated;
grant execute on function public.lock_week(uuid, int, timestamptz) to authenticated;
revoke all on function public.week_pick_status(uuid, int) from public, anon;
revoke all on function public.set_rebuy_price(uuid, int, numeric) from public, anon;
revoke all on function public.prize_pool(uuid) from public, anon;
revoke all on function public.register_device_token(text, text) from public, anon;
revoke all on function public.unregister_device_token(text) from public, anon;
revoke all on function public.set_notification_prefs(boolean, int[]) from public, anon;
grant execute on function public.week_pick_status(uuid, int) to authenticated;
revoke all on function public.resolve_wipeout(uuid, int, text) from public, anon;
grant execute on function public.resolve_wipeout(uuid, int, text) to authenticated;
grant execute on function public.set_rebuy_price(uuid, int, numeric) to authenticated;
grant execute on function public.prize_pool(uuid) to authenticated;
grant execute on function public.register_device_token(text, text) to authenticated;
grant execute on function public.unregister_device_token(text) to authenticated;
grant execute on function public.set_notification_prefs(boolean, int[]) to authenticated;
revoke all on function public.pick_is_locked(uuid, int, text) from public, anon;
revoke all on function public.pick_result(uuid, int, text, text) from public, anon;
revoke all on function public.member_status(uuid) from public, anon;
revoke all on function public.week_pick_counts(uuid, int) from public, anon;
revoke all on function public.week_pick_players(uuid, int, text) from public, anon;
revoke all on function public.submit_pick(uuid, int, text) from public, anon;
revoke all on function public.join_league(text, text) from public, anon;
revoke all on function public.update_league_rules(uuid, boolean, int, int, numeric, numeric, text, int, text, timestamptz, boolean, int) from public, anon;
revoke all on function public.record_payment(uuid, uuid, text, numeric, boolean, text) from public, anon;
revoke all on function public.set_payment_paid(bigint, boolean) from public, anon;
revoke all on function public.approve_rebuy(uuid, uuid, int, boolean) from public, anon;
revoke all on function public.override_pick_result(uuid, uuid, int, text, text) from public, anon;
revoke all on function public.remove_member(uuid, uuid) from public, anon;
revoke all on function public.set_member_role(uuid, uuid, text) from public, anon;

grant execute on function public.pick_is_locked(uuid, int, text) to authenticated;
grant execute on function public.pick_result(uuid, int, text, text) to authenticated;
grant execute on function public.member_status(uuid) to authenticated;
grant execute on function public.week_pick_counts(uuid, int) to authenticated;
grant execute on function public.week_pick_players(uuid, int, text) to authenticated;
grant execute on function public.submit_pick(uuid, int, text) to authenticated;
grant execute on function public.join_league(text, text) to authenticated;
grant execute on function public.update_league_rules(uuid, boolean, int, int, numeric, numeric, text, int, text, timestamptz, boolean, int) to authenticated;
grant execute on function public.record_payment(uuid, uuid, text, numeric, boolean, text) to authenticated;
grant execute on function public.set_payment_paid(bigint, boolean) to authenticated;
grant execute on function public.approve_rebuy(uuid, uuid, int, boolean) to authenticated;
grant execute on function public.override_pick_result(uuid, uuid, int, text, text) to authenticated;
grant execute on function public.remove_member(uuid, uuid) to authenticated;
grant execute on function public.set_member_role(uuid, uuid, text) to authenticated;
