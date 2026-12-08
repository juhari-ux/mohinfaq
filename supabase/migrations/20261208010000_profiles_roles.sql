-- Profil pengguna + role (pending/editor/admin). Hanya editor/admin boleh ubah infaq_locations.
-- Belum dilaksanakan. Lihat blok rollback di hujung fail.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

-- ---------- profiles ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  email text,
  role text not null default 'pending'
    check (role in ('pending', 'editor', 'admin')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  to authenticated
  using (id = (select auth.uid()));

-- Tiada polisi INSERT/UPDATE/DELETE: role hanya diubah admin melalui dashboard (service role).
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;

-- ---------- trigger cipta profil ----------
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, email)
  values (new.id, new.raw_user_meta_data ->> 'full_name', new.email)
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- ---------- can_edit ----------
create or replace function private.can_edit()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('editor', 'admin')
  );
$$;
revoke all on function private.can_edit() from public, anon;
grant execute on function private.can_edit() to authenticated;

-- ---------- infaq_locations: ganti polisi ----------
drop policy if exists "infaq_insert_authenticated" on public.infaq_locations;
drop policy if exists "infaq_update_authenticated" on public.infaq_locations;
drop policy if exists "infaq_delete_authenticated" on public.infaq_locations;

create policy "infaq_insert_editor"
  on public.infaq_locations for insert
  to authenticated
  with check ((select private.can_edit()));

create policy "infaq_update_editor"
  on public.infaq_locations for update
  to authenticated
  using ((select private.can_edit()))
  with check ((select private.can_edit()));

create policy "infaq_delete_editor"
  on public.infaq_locations for delete
  to authenticated
  using ((select private.can_edit()));
-- infaq_select_public kekal.

-- ---------- backfill pengguna sedia ada (semua 'pending') ----------
insert into public.profiles (id, full_name, email)
select u.id, u.raw_user_meta_data ->> 'full_name', u.email
from auth.users u
on conflict (id) do nothing;

-- Naikkan admin pertama secara manual (dashboard / SQL editor):
-- update public.profiles set role = 'admin' where email = '<emel-admin>';

-- ROLLBACK (jalankan manual kalau perlu):
-- drop policy if exists "infaq_insert_editor" on public.infaq_locations;
-- drop policy if exists "infaq_update_editor" on public.infaq_locations;
-- drop policy if exists "infaq_delete_editor" on public.infaq_locations;
-- create policy "infaq_insert_authenticated" on public.infaq_locations for insert to authenticated with check (auth.uid() is not null);
-- create policy "infaq_update_authenticated" on public.infaq_locations for update to authenticated using (auth.uid() is not null) with check (auth.uid() is not null);
-- create policy "infaq_delete_authenticated" on public.infaq_locations for delete to authenticated using (auth.uid() is not null);
-- drop trigger if exists on_auth_user_created on auth.users;
-- drop function if exists private.handle_new_user();
-- drop function if exists private.can_edit();
-- drop table if exists public.profiles;
-- revoke usage on schema private from authenticated;
-- drop schema if exists private;  -- hanya jika kosong
