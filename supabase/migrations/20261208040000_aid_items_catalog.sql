-- Katalog item induk (beras, gula, minyak ...). Pakej memilih item dari katalog (item_id),
-- bukan teks bebas. Isi pakej disalin (snapshot) ke rekod bantuan semasa pakej diberi.
-- Lihat docs/data/katalog-item.md.
-- Keadaan DB semasa ketika ditulis: 0 pakej, 0 item pakej, 0 aid_record_packages (pemindahan data kosong,
-- tetapi langkah pemindahan ditulis supaya selamat kalau data sudah wujud).
-- PERHATIAN: lajur aid_package_items.item_name dan unit dibuang; app lama tidak serasi. Deploy app baru serentak.

-- ---------- 1. aid_items (data induk) ----------
create table public.aid_items (
  id bigint generated always as identity primary key,
  name text not null check (char_length(trim(name)) between 1 and 80),
  unit text not null check (unit in ('kg', 'g', 'liter', 'ml', 'paket', 'botol', 'tin', 'kotak', 'unit')),
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index aid_items_name_unique on public.aid_items (lower(trim(name)));
create trigger trg_set_updated_at
  before update on public.aid_items
  for each row execute function public.set_updated_at();

-- Unit tidak boleh ditukar selepas item dipakai (elak jumlah campur unit).
create or replace function private.check_aid_item_unit_locked()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.unit is distinct from old.unit and (
    exists (select 1 from public.aid_package_items where item_id = old.id)
    or exists (select 1 from public.aid_record_package_items where item_id = old.id)
  ) then
    raise exception 'Unit item yang sudah dipakai tidak boleh ditukar.' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.check_aid_item_unit_locked() from public, anon;
-- (trigger dipasang selepas jadual rujukan wujud, lihat bawah)

-- ---------- 2. sandaran + pemindahan aid_package_items ----------
create table private.aid_package_items_backup_20261208 as table public.aid_package_items;
revoke all on private.aid_package_items_backup_20261208 from public, anon, authenticated;

insert into public.aid_items (name, unit)
select min(trim(item_name)), min(trim(unit))
from public.aid_package_items
group by lower(trim(item_name));

alter table public.aid_package_items
  add column item_id bigint references public.aid_items (id) on delete restrict;

update public.aid_package_items i
set item_id = c.id
from public.aid_items c
where lower(trim(i.item_name)) = lower(trim(c.name));

do $$
begin
  if exists (select 1 from public.aid_package_items where item_id is null) then
    raise exception 'Pemindahan gagal: ada item pakej tanpa item_id.';
  end if;
end $$;

alter table public.aid_package_items alter column item_id set not null;
alter table public.aid_package_items drop column item_name;
alter table public.aid_package_items drop column unit;
create index idx_aid_package_items_item on public.aid_package_items (item_id);
create unique index aid_package_items_unique_item on public.aid_package_items (package_id, item_id);

-- Item arkib tidak boleh ditambah ke pakej baharu.
create or replace function private.check_aid_item_active()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if (tg_op = 'INSERT' or new.item_id is distinct from old.item_id)
     and exists (select 1 from public.aid_items where id = new.item_id and archived_at is not null) then
    raise exception 'Item ini sudah diarkib dan tidak boleh ditambah ke pakej.' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.check_aid_item_active() from public, anon;
create trigger trg_check_aid_item_active
  before insert or update on public.aid_package_items
  for each row execute function private.check_aid_item_active();

-- ---------- 3. aid_record_package_items (snapshot isi pakej semasa diberi) ----------
create table public.aid_record_package_items (
  aid_record_id bigint not null,
  package_id bigint not null,
  item_id bigint not null references public.aid_items (id) on delete restrict,
  item_name text not null,
  unit text not null,
  quantity numeric(10, 2) not null check (quantity > 0),
  primary key (aid_record_id, package_id, item_id),
  foreign key (aid_record_id, package_id)
    references public.aid_record_packages (aid_record_id, package_id) on delete cascade
);
create index idx_aid_record_package_items_item on public.aid_record_package_items (item_id);

-- Isi snapshot untuk pakej yang sudah diberi (kosong pada DB semasa).
insert into public.aid_record_package_items (aid_record_id, package_id, item_id, item_name, unit, quantity)
select rp.aid_record_id, rp.package_id, i.item_id, c.name, c.unit, i.quantity
from public.aid_record_packages rp
join public.aid_package_items i on i.package_id = rp.package_id
join public.aid_items c on c.id = i.item_id;

create trigger trg_check_aid_item_unit_locked
  before update on public.aid_items
  for each row execute function private.check_aid_item_unit_locked();

-- ---------- 4. RLS ----------
alter table public.aid_items enable row level security;
alter table public.aid_record_package_items enable row level security;

create policy "items_select_editor" on public.aid_items
  for select to authenticated using ((select private.can_edit()));
create policy "items_insert_admin" on public.aid_items
  for insert to authenticated with check ((select private.is_admin()));
create policy "items_update_admin" on public.aid_items
  for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "items_delete_admin" on public.aid_items
  for delete to authenticated using ((select private.is_admin()));

-- Snapshot ditulis melalui set_aid_packages (security invoker) oleh editor; tiada update.
create policy "record_package_items_select_editor" on public.aid_record_package_items
  for select to authenticated using ((select private.can_edit()));
create policy "record_package_items_insert_editor" on public.aid_record_package_items
  for insert to authenticated with check ((select private.can_edit()));
create policy "record_package_items_delete_editor" on public.aid_record_package_items
  for delete to authenticated using ((select private.can_edit()));

revoke all on public.aid_items, public.aid_record_package_items from anon;
revoke truncate, trigger, references on public.aid_items, public.aid_record_package_items from authenticated;
revoke update on public.aid_record_package_items from authenticated;

-- ---------- 5. RPC ----------
-- set_aid_packages: pakej yang sudah ada pada rekod kekal dengan snapshot asal;
-- hanya pakej baharu disnapshot daripada isi pakej semasa.
create or replace function public.set_aid_packages(p_aid_record_id bigint, p_packages jsonb)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_existing bigint[];
begin
  if not (select private.can_edit()) then
    raise exception 'Tiada kebenaran.' using errcode = '42501';
  end if;

  select coalesce(array_agg(package_id), '{}') into v_existing
  from public.aid_record_packages where aid_record_id = p_aid_record_id;

  delete from public.aid_record_packages
  where aid_record_id = p_aid_record_id
    and package_id not in (
      select x.package_id
      from jsonb_to_recordset(coalesce(p_packages, '[]'::jsonb)) as x (package_id bigint, quantity smallint)
      where x.quantity > 0
    );

  insert into public.aid_record_packages (aid_record_id, package_id, quantity)
  select p_aid_record_id, x.package_id, max(x.quantity)
  from jsonb_to_recordset(coalesce(p_packages, '[]'::jsonb)) as x (package_id bigint, quantity smallint)
  where x.quantity > 0
  group by x.package_id
  on conflict (aid_record_id, package_id) do update set quantity = excluded.quantity;

  insert into public.aid_record_package_items (aid_record_id, package_id, item_id, item_name, unit, quantity)
  select rp.aid_record_id, rp.package_id, i.item_id, c.name, c.unit, i.quantity
  from public.aid_record_packages rp
  join public.aid_package_items i on i.package_id = rp.package_id
  join public.aid_items c on c.id = i.item_id
  where rp.aid_record_id = p_aid_record_id
    and rp.package_id <> all (v_existing);
end;
$$;

-- copy_activity_packages: sama seperti dahulu, tetapi salin item_id dan langkau item arkib.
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
    insert into public.aid_package_items (package_id, item_id, quantity, sort_order)
    select v_new, i.item_id, i.quantity, i.sort_order
    from public.aid_package_items i
    join public.aid_items c on c.id = i.item_id
    where i.package_id = r.id and c.archived_at is null;
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- activity_stock_summary: kumpul ikut item_id daripada snapshot; pulangan bertambah item_id.
drop function public.activity_stock_summary(bigint);
create function public.activity_stock_summary(p_activity_id bigint)
returns table (item_id bigint, item_name text, unit text, total_quantity numeric)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.name, c.unit, sum(s.quantity * rp.quantity)
  from public.aid_record_packages rp
  join public.aid_records r on r.id = rp.aid_record_id
  join public.aid_record_package_items s
    on s.aid_record_id = rp.aid_record_id and s.package_id = rp.package_id
  join public.aid_items c on c.id = s.item_id
  where r.activity_id = p_activity_id
  group by c.id, c.name, c.unit
  order by c.name, c.id;
$$;

revoke all on function public.set_aid_packages(bigint, jsonb) from public, anon;
revoke all on function public.copy_activity_packages(bigint, bigint) from public, anon;
revoke all on function public.activity_stock_summary(bigint) from public, anon;
grant execute on function public.set_aid_packages(bigint, jsonb) to authenticated;
grant execute on function public.copy_activity_packages(bigint, bigint) to authenticated;
grant execute on function public.activity_stock_summary(bigint) to authenticated;

-- ROLLBACK (manual; hanya selamat jika belum ada data baharu dalam katalog):
-- drop function if exists public.activity_stock_summary(bigint);
-- (pulihkan tiga fungsi daripada 20261208030000_aid_packages.sql)
-- drop table if exists public.aid_record_package_items;
-- drop trigger if exists trg_check_aid_item_active on public.aid_package_items;
-- drop function if exists private.check_aid_item_active();
-- alter table public.aid_package_items add column item_name text, add column unit text;
-- update public.aid_package_items i set item_name = c.name, unit = c.unit from public.aid_items c where c.id = i.item_id;
-- alter table public.aid_package_items alter column item_name set not null, alter column unit set not null;
-- alter table public.aid_package_items drop column item_id;
-- drop table if exists public.aid_items;
-- drop function if exists private.check_aid_item_unit_locked();
-- drop table if exists private.aid_package_items_backup_20261208;
