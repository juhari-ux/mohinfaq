-- Item terus dalam rekod bantuan (tanpa pakej) + RPC atomik simpan rekod, pakej dan item.
-- Bergantung pada 20261208020000, 20261208030000 dan 20261208040000 (mesti sudah apply).
-- Tambahan sahaja: tiada data sedia ada diubah atau dibuang. Lihat docs/data/item-terus.md.

-- ---------- 1. aid_record_items (snapshot nama/unit semasa item diberi) ----------
create table public.aid_record_items (
  aid_record_id bigint not null references public.aid_records (id) on delete cascade,
  item_id bigint not null references public.aid_items (id) on delete restrict,
  item_name text not null,
  unit text not null,
  quantity numeric(10, 2) not null check (quantity > 0),
  created_at timestamptz not null default now(),
  primary key (aid_record_id, item_id)
);
create index idx_aid_record_items_item on public.aid_record_items (item_id);

-- Item arkib tidak boleh ditambah (guna semula fungsi sedia ada; ia hanya baca new.item_id).
create trigger trg_check_aid_item_active
  before insert or update on public.aid_record_items
  for each row execute function private.check_aid_item_active();

-- Kunci unit item juga mesti meliputi item terus (ganti fungsi sedia ada).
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
    or exists (select 1 from public.aid_record_items where item_id = old.id)
  ) then
    raise exception 'Unit item yang sudah dipakai tidak boleh ditukar.' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.check_aid_item_unit_locked() from public, anon;

-- ---------- 2. RLS ----------
alter table public.aid_record_items enable row level security;

create policy "record_items_select_editor" on public.aid_record_items
  for select to authenticated using ((select private.can_edit()));
create policy "record_items_insert_editor" on public.aid_record_items
  for insert to authenticated with check ((select private.can_edit()));
create policy "record_items_update_editor" on public.aid_record_items
  for update to authenticated
  using ((select private.can_edit())) with check ((select private.can_edit()));
create policy "record_items_delete_editor" on public.aid_record_items
  for delete to authenticated using ((select private.can_edit()));

revoke all on public.aid_record_items from anon;
revoke truncate, trigger, references on public.aid_record_items from authenticated;
-- Hanya kuantiti boleh diubah; snapshot nama/unit dan item_id tetap.
revoke update on public.aid_record_items from authenticated;
grant update (quantity) on public.aid_record_items to authenticated;

-- ---------- 3. RPC simpan rekod + pakej + item (atomik) ----------
-- p_record_id null = cipta (p_record mesti ada activity_id dan recipient_id); ada nilai = ubah
-- (activity_id dan recipient_id diabaikan). Medan p_record: aid_type, amount_rm, household_size,
-- monthly_income_rm, housing, tags (array), notes, given_at. Pada ubah, medan lain diganti penuh
-- (kecuali given_at: kosong = kekal).
-- p_packages: [{"package_id":1,"quantity":2}]; p_items: [{"item_id":5,"quantity":3}].
-- Senarai kosong/null = tiada pakej/item. Seluruh fungsi satu transaksi: ralat apa pun batalkan semua.
-- aid_type: ada pakej -> 'pakej' (termasuk campuran pakej + item); tiada pakej tetapi ada item ->
-- 'barang'; tiada kedua-duanya -> nilai daripada p_record, atau 'tunai' jika ada amount_rm, atau 'lain'.
create or replace function public.save_aid_record(
  p_record_id bigint,
  p_record jsonb,
  p_packages jsonb default '[]'::jsonb,
  p_items jsonb default '[]'::jsonb
)
returns bigint
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_id bigint := p_record_id;
  v_tags text[];
  v_in integer;
  v_found integer;
begin
  if not (select private.can_edit()) then
    raise exception 'Tiada kebenaran.' using errcode = '42501';
  end if;
  if p_record is null or jsonb_typeof(p_record) <> 'object' then
    raise exception 'Data rekod tidak sah.' using errcode = '22023';
  end if;

  select coalesce(array_agg(t), '{}') into v_tags
  from jsonb_array_elements_text(coalesce(p_record -> 'tags', '[]'::jsonb)) as t;

  if v_id is null then
    insert into public.aid_records (
      activity_id, recipient_id, aid_type, amount_rm, household_size,
      monthly_income_rm, housing, tags, notes, given_at
    ) values (
      (p_record ->> 'activity_id')::bigint,
      (p_record ->> 'recipient_id')::bigint,
      coalesce(p_record ->> 'aid_type', case when (p_record ->> 'amount_rm') is not null then 'tunai' else 'lain' end),
      (p_record ->> 'amount_rm')::numeric,
      (p_record ->> 'household_size')::smallint,
      (p_record ->> 'monthly_income_rm')::numeric,
      p_record ->> 'housing',
      v_tags,
      p_record ->> 'notes',
      coalesce((p_record ->> 'given_at')::timestamptz, now())
    ) returning id into v_id;
  else
    update public.aid_records set
      aid_type = coalesce(p_record ->> 'aid_type', case when (p_record ->> 'amount_rm') is not null then 'tunai' else 'lain' end),
      amount_rm = (p_record ->> 'amount_rm')::numeric,
      household_size = (p_record ->> 'household_size')::smallint,
      monthly_income_rm = (p_record ->> 'monthly_income_rm')::numeric,
      housing = p_record ->> 'housing',
      tags = v_tags,
      notes = p_record ->> 'notes',
      given_at = coalesce((p_record ->> 'given_at')::timestamptz, given_at)
    where id = v_id;
    if not found then
      raise exception 'Rekod bantuan tidak wujud atau tiada kebenaran.' using errcode = 'P0002';
    end if;
  end if;

  -- Pakej: guna semula logik sedia ada (snapshot pakej sedia ada kekal).
  perform public.set_aid_packages(v_id, coalesce(p_packages, '[]'::jsonb));

  -- Item terus: sahkan semua item_id wujud sebelum ubah apa-apa.
  select count(distinct x.item_id), count(distinct c.id) into v_in, v_found
  from jsonb_to_recordset(coalesce(p_items, '[]'::jsonb)) as x (item_id bigint, quantity numeric)
  left join public.aid_items c on c.id = x.item_id
  where x.quantity > 0;
  if v_in <> v_found then
    raise exception 'Ada item yang tidak wujud dalam katalog.' using errcode = '23503';
  end if;

  delete from public.aid_record_items
  where aid_record_id = v_id
    and item_id not in (
      select x.item_id
      from jsonb_to_recordset(coalesce(p_items, '[]'::jsonb)) as x (item_id bigint, quantity numeric)
      where x.quantity > 0
    );

  -- Item sedia ada: kemas kini kuantiti sahaja (snapshot asal kekal, item arkib lama tidak disekat).
  update public.aid_record_items ri set quantity = n.qty
  from (
    select x.item_id, sum(x.quantity) as qty
    from jsonb_to_recordset(coalesce(p_items, '[]'::jsonb)) as x (item_id bigint, quantity numeric)
    where x.quantity > 0
    group by x.item_id
  ) n
  where ri.aid_record_id = v_id and ri.item_id = n.item_id and ri.quantity <> n.qty;

  -- Item baharu: snapshot nama/unit katalog semasa (item arkib ditolak oleh trigger).
  insert into public.aid_record_items (aid_record_id, item_id, item_name, unit, quantity)
  select v_id, c.id, c.name, c.unit, sum(x.quantity)
  from jsonb_to_recordset(coalesce(p_items, '[]'::jsonb)) as x (item_id bigint, quantity numeric)
  join public.aid_items c on c.id = x.item_id
  where x.quantity > 0
    and not exists (
      select 1 from public.aid_record_items e
      where e.aid_record_id = v_id and e.item_id = c.id
    )
  group by c.id, c.name, c.unit;

  update public.aid_records set aid_type = case
    when exists (select 1 from public.aid_record_packages where aid_record_id = v_id) then 'pakej'
    when exists (select 1 from public.aid_record_items where aid_record_id = v_id) then 'barang'
    else aid_type
  end
  where id = v_id;

  return v_id;
end;
$$;

revoke all on function public.save_aid_record(bigint, jsonb, jsonb, jsonb) from public, anon;
grant execute on function public.save_aid_record(bigint, jsonb, jsonb, jsonb) to authenticated;

-- ---------- 4. activity_stock_summary: item pakej + item terus ----------
-- Tandatangan dan jenis pulangan sama seperti 20261208040000 (create or replace sahaja).
create or replace function public.activity_stock_summary(p_activity_id bigint)
returns table (item_id bigint, item_name text, unit text, total_quantity numeric)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.name, c.unit, sum(u.qty)
  from (
    select s.item_id, s.quantity * rp.quantity as qty
    from public.aid_record_packages rp
    join public.aid_records r on r.id = rp.aid_record_id
    join public.aid_record_package_items s
      on s.aid_record_id = rp.aid_record_id and s.package_id = rp.package_id
    where r.activity_id = p_activity_id
    union all
    select ri.item_id, ri.quantity
    from public.aid_record_items ri
    join public.aid_records r on r.id = ri.aid_record_id
    where r.activity_id = p_activity_id
  ) u
  join public.aid_items c on c.id = u.item_id
  group by c.id, c.name, c.unit
  order by c.name, c.id;
$$;

revoke all on function public.activity_stock_summary(bigint) from public, anon;
grant execute on function public.activity_stock_summary(bigint) to authenticated;

-- ---------- 5. Kunci tarikh (pengguna setuju 2026-12-09) ----------
-- Tolak rekod bantuan BARU oleh editor bila aktiviti tidak berjalan; admin dikecualikan.
-- Hari ini ikut waktu Malaysia. starts_on kosong = tiada had mula; ends_on kosong = masih dibuka.
create or replace function private.check_activity_open_for_aid()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  if (select private.is_admin()) then
    return new;
  end if;
  if not exists (
    select 1 from public.activities a
    where a.id = new.activity_id
      and (a.starts_on is null or a.starts_on <= v_today)
      and (a.ends_on is null or a.ends_on >= v_today)
  ) then
    raise exception 'Aktiviti ini tidak sedang berjalan.' using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function private.check_activity_open_for_aid() from public, anon;
create trigger trg_check_activity_open_for_aid
  before insert on public.aid_records
  for each row execute function private.check_activity_open_for_aid();

-- ROLLBACK (manual; item terus dalam jadual akan hilang):
-- drop trigger if exists trg_check_activity_open_for_aid on public.aid_records;
-- drop function if exists private.check_activity_open_for_aid();
-- drop function if exists public.save_aid_record(bigint, jsonb, jsonb, jsonb);
-- (pulihkan activity_stock_summary daripada 20261208040000_aid_items_catalog.sql)
-- (pulihkan private.check_aid_item_unit_locked daripada 20261208040000_aid_items_catalog.sql)
-- drop table if exists public.aid_record_items;
