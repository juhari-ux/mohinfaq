-- Pakej bantuan: setiap aktiviti ada pakej sendiri (cth "Pakej A": beras 10 kg, minyak 1 liter ...).
-- Satu rekod bantuan boleh mengandungi beberapa pakej dengan bilangan (cth 2 x Pakej A + 1 x Pakej B).
-- Pakej diurus admin; pakej yang diberi (aid_record_packages) hanya untuk editor/admin.
-- Tambahan sahaja: tiada data sedia ada diubah selain senarai jenis bantuan (tambah 'pakej').

-- ---------- jenis bantuan 'pakej' ----------
alter table public.aid_records drop constraint aid_records_aid_type_check;
alter table public.aid_records add constraint aid_records_aid_type_check
  check (aid_type in ('tunai', 'barang', 'makanan', 'pakej', 'lain'));

-- ---------- aid_packages ----------
create table public.aid_packages (
  id bigint generated always as identity primary key,
  activity_id bigint not null references public.activities (id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  notes text,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index aid_packages_name_per_activity
  on public.aid_packages (activity_id, lower(trim(name)));
create trigger trg_set_updated_at
  before update on public.aid_packages
  for each row execute function public.set_updated_at();

-- ---------- aid_package_items ----------
create table public.aid_package_items (
  id bigint generated always as identity primary key,
  package_id bigint not null references public.aid_packages (id) on delete cascade,
  item_name text not null check (char_length(trim(item_name)) between 1 and 80),
  quantity numeric(10, 2) not null check (quantity > 0),
  unit text not null check (char_length(trim(unit)) between 1 and 20),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index idx_aid_package_items_package on public.aid_package_items (package_id);
create trigger trg_set_updated_at
  before update on public.aid_package_items
  for each row execute function public.set_updated_at();

-- ---------- aid_record_packages ----------
create table public.aid_record_packages (
  aid_record_id bigint not null references public.aid_records (id) on delete cascade,
  package_id bigint not null references public.aid_packages (id) on delete restrict,
  quantity smallint not null default 1 check (quantity between 1 and 20),
  primary key (aid_record_id, package_id)
);
create index idx_aid_record_packages_package on public.aid_record_packages (package_id);

-- Pakej mesti dari aktiviti yang sama dengan rekod bantuan.
create or replace function private.check_aid_package_activity()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from public.aid_records r
    join public.aid_packages p on p.activity_id = r.activity_id
    where r.id = new.aid_record_id and p.id = new.package_id
  ) then
    raise exception 'Pakej mesti dari aktiviti yang sama dengan rekod bantuan.' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.check_aid_package_activity() from public, anon;

create trigger trg_check_aid_package_activity
  before insert or update on public.aid_record_packages
  for each row execute function private.check_aid_package_activity();

-- ---------- RLS ----------
alter table public.aid_packages enable row level security;
alter table public.aid_package_items enable row level security;
alter table public.aid_record_packages enable row level security;

create policy "packages_select_editor" on public.aid_packages
  for select to authenticated using ((select private.can_edit()));
create policy "packages_insert_admin" on public.aid_packages
  for insert to authenticated with check ((select private.is_admin()));
create policy "packages_update_admin" on public.aid_packages
  for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "packages_delete_admin" on public.aid_packages
  for delete to authenticated using ((select private.is_admin()));

create policy "package_items_select_editor" on public.aid_package_items
  for select to authenticated using ((select private.can_edit()));
create policy "package_items_insert_admin" on public.aid_package_items
  for insert to authenticated with check ((select private.is_admin()));
create policy "package_items_update_admin" on public.aid_package_items
  for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "package_items_delete_admin" on public.aid_package_items
  for delete to authenticated using ((select private.is_admin()));

create policy "record_packages_select_editor" on public.aid_record_packages
  for select to authenticated using ((select private.can_edit()));
create policy "record_packages_insert_editor" on public.aid_record_packages
  for insert to authenticated with check ((select private.can_edit()));
create policy "record_packages_update_editor" on public.aid_record_packages
  for update to authenticated
  using ((select private.can_edit())) with check ((select private.can_edit()));
create policy "record_packages_delete_editor" on public.aid_record_packages
  for delete to authenticated using ((select private.can_edit()));

revoke all on public.aid_packages, public.aid_package_items, public.aid_record_packages from anon;
revoke truncate, trigger, references
  on public.aid_packages, public.aid_package_items, public.aid_record_packages from authenticated;

-- ---------- RPC ----------
-- Ganti set pakej bagi satu rekod bantuan dalam satu transaksi.
-- p_packages: [{"package_id": 1, "quantity": 2}, ...]; senarai kosong membuang semua pakej.
create or replace function public.set_aid_packages(p_aid_record_id bigint, p_packages jsonb)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not (select private.can_edit()) then
    raise exception 'Tiada kebenaran.' using errcode = '42501';
  end if;
  delete from public.aid_record_packages where aid_record_id = p_aid_record_id;
  insert into public.aid_record_packages (aid_record_id, package_id, quantity)
  select p_aid_record_id, x.package_id, x.quantity
  from jsonb_to_recordset(coalesce(p_packages, '[]'::jsonb)) as x (package_id bigint, quantity smallint)
  where x.quantity > 0;
end;
$$;

-- Salin pakej (dan isinya) dari aktiviti lain; pakej yang namanya sudah wujud dilangkau.
create or replace function public.copy_activity_packages(p_from bigint, p_to bigint)
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_count integer := 0;
  v_new bigint;
  r record;
begin
  if not (select private.is_admin()) then
    raise exception 'Hanya admin boleh menyalin pakej.' using errcode = '42501';
  end if;
  if p_from = p_to then
    raise exception 'Aktiviti sumber dan sasaran sama.' using errcode = '22023';
  end if;
  for r in
    select p.* from public.aid_packages p
    where p.activity_id = p_from
      and not exists (
        select 1 from public.aid_packages q
        where q.activity_id = p_to and lower(trim(q.name)) = lower(trim(p.name))
      )
    order by p.sort_order, p.id
  loop
    insert into public.aid_packages (activity_id, name, notes, sort_order)
    values (p_to, r.name, r.notes, r.sort_order)
    returning id into v_new;
    insert into public.aid_package_items (package_id, item_name, quantity, unit, sort_order)
    select v_new, i.item_name, i.quantity, i.unit, i.sort_order
    from public.aid_package_items i where i.package_id = r.id;
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- Ringkasan stok: jumlah setiap barang yang diberi dalam satu aktiviti.
create or replace function public.activity_stock_summary(p_activity_id bigint)
returns table (item_name text, unit text, total_quantity numeric)
language sql
stable
security invoker
set search_path = ''
as $$
  select min(i.item_name), min(i.unit), sum(i.quantity * rp.quantity)
  from public.aid_record_packages rp
  join public.aid_records r on r.id = rp.aid_record_id
  join public.aid_package_items i on i.package_id = rp.package_id
  where r.activity_id = p_activity_id
  group by lower(trim(i.item_name)), lower(trim(i.unit))
  order by 1, 2;
$$;

-- Bilangan setiap pakej yang diberi dalam satu aktiviti (termasuk yang belum diberi: 0).
create or replace function public.activity_package_counts(p_activity_id bigint)
returns table (package_id bigint, name text, total bigint)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.id, p.name, coalesce(sum(rp.quantity), 0)::bigint
  from public.aid_packages p
  left join public.aid_record_packages rp on rp.package_id = p.id
  where p.activity_id = p_activity_id
  group by p.id, p.name, p.sort_order
  order by p.sort_order, p.id;
$$;

revoke all on function public.set_aid_packages(bigint, jsonb) from public, anon;
revoke all on function public.copy_activity_packages(bigint, bigint) from public, anon;
revoke all on function public.activity_stock_summary(bigint) from public, anon;
revoke all on function public.activity_package_counts(bigint) from public, anon;
grant execute on function public.set_aid_packages(bigint, jsonb) to authenticated;
grant execute on function public.copy_activity_packages(bigint, bigint) to authenticated;
grant execute on function public.activity_stock_summary(bigint) to authenticated;
grant execute on function public.activity_package_counts(bigint) to authenticated;

-- ROLLBACK (jalankan manual kalau perlu):
-- drop function if exists public.activity_package_counts(bigint);
-- drop function if exists public.activity_stock_summary(bigint);
-- drop function if exists public.copy_activity_packages(bigint, bigint);
-- drop function if exists public.set_aid_packages(bigint, jsonb);
-- drop table if exists public.aid_record_packages;
-- drop function if exists private.check_aid_package_activity();
-- drop table if exists public.aid_package_items;
-- drop table if exists public.aid_packages;
-- update public.aid_records set aid_type = 'barang' where aid_type = 'pakej';
-- alter table public.aid_records drop constraint aid_records_aid_type_check;
-- alter table public.aid_records add constraint aid_records_aid_type_check
--   check (aid_type in ('tunai', 'barang', 'makanan', 'lain'));
