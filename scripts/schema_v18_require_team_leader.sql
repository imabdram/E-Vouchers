-- =============================================================================
-- v18: a sales rep must have a team leader
--
-- Enforced for new writes only (a trigger, not a CHECK constraint), so existing
-- rows are not invalidated by history. The website and the Edge Function check
-- first; this is the rule that actually holds.
--
-- Run after v17. Safe to re-run.
-- =============================================================================

create or replace function public.users_require_team_leader()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  leader public.users;
begin
  if coalesce(new.role, '') <> 'sales_rep' then
    return new;
  end if;

  if new.team_leader_id is null then
    raise exception 'A sales rep needs a team leader'
      using errcode = '23514';
  end if;

  select * into leader from public.users where id = new.team_leader_id;

  if leader.id is null or leader.role <> 'team_leader' then
    raise exception 'That account is not a team leader'
      using errcode = '23514';
  end if;

  if not leader.active then
    raise exception 'That team leader is disabled'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

drop trigger if exists users_require_team_leader on public.users;
create trigger users_require_team_leader
  before insert or update on public.users
  for each row execute function public.users_require_team_leader();

do $$
begin
  raise notice 'v18 OK: sales reps must belong to an active team leader.';
end $$;
