-- =============================================================================
-- v17: a supervisor's profile must carry their REGION
--
-- v_my_profile joined regions through the outlet. A supervisor has no outlet, so
-- region_id / region_name came back NULL even when users.region_id was set. That
-- broke the website in three places: the sidebar showed no region, the New user
-- dialog did not preselect the region (so the outlet list stayed empty), and any
-- client-side scoping that reads profile.region_id saw nothing.
--
-- Run after v16. Safe to re-run.
-- =============================================================================

drop view if exists public.v_my_profile;
create view public.v_my_profile
with (security_invoker = true)
as
select
  u.id            as user_id,
  u.username,
  u.full_name,
  u.phone,
  u.role,
  u.outlet_id,
  o.name          as outlet_name,
  -- The region on the profile wins; the outlet's region is the fallback.
  coalesce(u.region_id, o.region_id) as region_id,
  reg.name        as region_name,
  z.id            as zone_id,
  z.name          as zone_name,
  u.team_leader_id,
  tl.full_name    as team_leader_name,
  u.active
from public.users u
left join public.outlets o on o.id = u.outlet_id
left join public.regions reg on reg.id = coalesce(u.region_id, o.region_id)
left join public.zones   z on z.id = reg.zone_id
left join public.users  tl on tl.id = u.team_leader_id
where u.auth_user_id = auth.uid();

grant select on public.v_my_profile to authenticated;
revoke all on public.v_my_profile from anon;

-- The leaderboard view has the same flaw for supervisors with no outlet, but it
-- reports people (who do have outlets), so it only needs the region name fixed.
drop view if exists public.v_rep_scan_counts;
create view public.v_rep_scan_counts
with (security_invoker = true)
as
select
  u.id             as user_id,
  u.full_name,
  u.username,
  u.role,
  u.active,
  o.id             as outlet_id,
  o.name           as outlet_name,
  reg.id           as region_id,
  reg.name         as region_name,
  z.id             as zone_id,
  z.name           as zone_name,
  tl.full_name     as team_leader_name,
  count(s.id) filter (
    where (s.created_at at time zone 'Africa/Mogadishu')::date
        = (now() at time zone 'Africa/Mogadishu')::date
  )                as scans_today,
  count(s.id)      as scans_total
from public.users u
left join public.outlets o on o.id = u.outlet_id
left join public.regions reg on reg.id = coalesce(u.region_id, o.region_id)
left join public.zones   z on z.id = reg.zone_id
left join public.users  tl on tl.id = u.team_leader_id
left join public.scans   s on s.sales_rep_id = u.id
group by u.id, u.full_name, u.username, u.role, u.active,
         o.id, o.name, reg.id, reg.name, z.id, z.name, tl.full_name;

grant select on public.v_rep_scan_counts to authenticated;
revoke all on public.v_rep_scan_counts from anon;

do $$
begin
  raise notice 'v17 OK: profile views carry the region for outlet-less supervisors.';
end $$;
