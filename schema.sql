-- FinancePro database setup for Supabase. Safe to run more than once.
-- Supabase: SQL Editor -> New query -> paste everything -> Run.

-- 1. Each user's private data (one row per user)
create table if not exists public.user_data (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.user_data enable row level security;

-- 2. Admins, blocked users and announcements
create table if not exists public.app_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.app_admins enable row level security;   -- no policies: only the functions below read it

create table if not exists public.blocked_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  blocked_at timestamptz not null default now()
);
alter table public.blocked_users enable row level security; -- no policies: only the functions below use it

create table if not exists public.announcements (
  id bigint generated always as identity primary key,
  message text not null check (char_length(message) between 1 and 500),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.announcements enable row level security;

-- 3. Helper functions
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.app_admins where user_id = (select auth.uid()));
$$;

create or replace function public.is_blocked() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocked_users where user_id = (select auth.uid()));
$$;

-- Admin: list users (no financial data, only account information)
create or replace function public.admin_list_users()
returns table (id uuid, email text, created_at timestamptz, last_sign_in_at timestamptz,
               last_saved timestamptz, blocked boolean, is_admin boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'Not allowed'; end if;
  return query
    select u.id, u.email::text, u.created_at, u.last_sign_in_at, d.updated_at,
           (b.user_id is not null), (a.user_id is not null)
    from auth.users u
    left join public.user_data d on d.user_id = u.id
    left join public.blocked_users b on b.user_id = u.id
    left join public.app_admins a on a.user_id = u.id
    order by u.created_at;
end $$;

-- Admin: block or unblock a user
create or replace function public.admin_set_blocked(target uuid, block boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'Not allowed'; end if;
  if target = (select auth.uid()) then raise exception 'You cannot block yourself'; end if;
  if block then
    insert into public.blocked_users (user_id) values (target) on conflict do nothing;
  else
    delete from public.blocked_users where user_id = target;
  end if;
end $$;

revoke execute on function public.is_admin(), public.is_blocked(), public.admin_list_users(), public.admin_set_blocked(uuid, boolean) from public, anon;
grant execute on function public.is_admin(), public.is_blocked(), public.admin_list_users(), public.admin_set_blocked(uuid, boolean) to authenticated;

-- 4. Privacy rules for user data: only your own row, and only while not blocked
drop policy if exists "read own data"   on public.user_data;
drop policy if exists "insert own data" on public.user_data;
drop policy if exists "update own data" on public.user_data;
drop policy if exists "delete own data" on public.user_data;
create policy "read own data"   on public.user_data for select to authenticated using ((select auth.uid()) = user_id and not public.is_blocked());
create policy "insert own data" on public.user_data for insert to authenticated with check ((select auth.uid()) = user_id and not public.is_blocked());
create policy "update own data" on public.user_data for update to authenticated using ((select auth.uid()) = user_id and not public.is_blocked()) with check ((select auth.uid()) = user_id and not public.is_blocked());
create policy "delete own data" on public.user_data for delete to authenticated using ((select auth.uid()) = user_id and not public.is_blocked());

-- 5. Announcements: every signed-in user reads visible ones; only admins write
drop policy if exists "read announcements"   on public.announcements;
drop policy if exists "admins add"           on public.announcements;
drop policy if exists "admins change"        on public.announcements;
drop policy if exists "admins remove"        on public.announcements;
create policy "read announcements" on public.announcements for select to authenticated using (active or public.is_admin());
create policy "admins add"    on public.announcements for insert to authenticated with check (public.is_admin());
create policy "admins change" on public.announcements for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "admins remove" on public.announcements for delete to authenticated using (public.is_admin());

-- 6. Make yourself admin (run once, AFTER you have registered in the app).
--    Replace the email with the one you registered with, remove the two dashes, then run this line:
-- insert into public.app_admins (user_id) select id from auth.users where email = 'YOUR_EMAIL@example.com' on conflict do nothing;
