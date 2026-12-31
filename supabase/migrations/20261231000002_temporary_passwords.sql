-- Temporary passwords: someone added in Users has to set their own password
-- before the backoffice opens. Until then is_staff() and is_admin() are false
-- for them, so every policy and RPC refuses them too, not only the screens.
-- They can still read their own staff_profiles row (staff_self_read).
--
-- Existing users keep working: the app can't tell who still has a temporary
-- password. Only the server (service role) clears the flag, after the password
-- has been changed.

alter table public.staff_profiles
  add column must_change_password boolean not null default false;

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.staff_profiles
                 where user_id = auth.uid() and active and not must_change_password)
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.staff_profiles
                 where user_id = auth.uid() and active and not must_change_password and role = 'admin')
$$;
