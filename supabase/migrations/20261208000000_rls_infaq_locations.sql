-- RLS infaq_locations: awam baca, hanya pengguna login boleh ubah.
-- Belum dilaksanakan. Lihat blok rollback di hujung fail.

alter table public.infaq_locations enable row level security;

drop policy if exists "Allow all operations" on public.infaq_locations;

create policy "infaq_select_public"
  on public.infaq_locations for select
  to anon, authenticated
  using (true);

create policy "infaq_insert_authenticated"
  on public.infaq_locations for insert
  to authenticated
  with check (auth.uid() is not null);

create policy "infaq_update_authenticated"
  on public.infaq_locations for update
  to authenticated
  using (auth.uid() is not null)
  with check (auth.uid() is not null);

create policy "infaq_delete_authenticated"
  on public.infaq_locations for delete
  to authenticated
  using (auth.uid() is not null);

revoke insert, update, delete, truncate, trigger, references
  on public.infaq_locations from anon;
revoke truncate, trigger, references
  on public.infaq_locations from authenticated;

-- Badan fungsi hanya guna now() (pg_catalog, sentiasa dicari) dan new.updated_at,
-- jadi search_path kosong selamat.
alter function public.set_updated_at() set search_path = '';

-- ROLLBACK (jalankan manual kalau perlu):
-- alter function public.set_updated_at() reset search_path;
-- grant truncate, trigger, references on public.infaq_locations to authenticated;
-- grant insert, update, delete, truncate, trigger, references on public.infaq_locations to anon;
-- drop policy if exists "infaq_select_public" on public.infaq_locations;
-- drop policy if exists "infaq_insert_authenticated" on public.infaq_locations;
-- drop policy if exists "infaq_update_authenticated" on public.infaq_locations;
-- drop policy if exists "infaq_delete_authenticated" on public.infaq_locations;
-- create policy "Allow all operations" on public.infaq_locations
--   for all to public using (true) with check (true);
-- alter table public.infaq_locations disable row level security;
