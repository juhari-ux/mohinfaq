-- Struktur baharu: penerima (recipients), aktiviti (activities), rekod bantuan (aid_records).
-- Seorang penerima boleh terima bantuan dalam banyak aktiviti, tetapi sekali sahaja bagi setiap aktiviti.
-- Rekod bantuan (isi rumah, pendapatan, OKU) hanya boleh dibaca dan diubah oleh editor/admin.
-- Aktiviti hanya diurus oleh admin. Data lama: 1 aktiviti "MohInfaq 2026", remark lama -> aid_records.notes.
-- Seluruh fail berjalan dalam satu transaksi; semakan di hujung membatalkan semuanya jika bilangan tidak sama.

-- ---------- sandaran (tidak didedahkan kepada API) ----------
create table private.infaq_locations_backup_20261208 as
  table public.infaq_locations;
revoke all on private.infaq_locations_backup_20261208 from public, anon, authenticated;

-- ---------- is_admin ----------
create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'
  );
$$;
revoke all on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to authenticated;

-- ---------- recipients (nama baharu infaq_locations; id, RLS dan trigger kekal) ----------
alter table public.infaq_locations rename to recipients;
alter table public.recipients rename constraint infaq_locations_pkey to recipients_pkey;
alter index public.idx_infaq_locations_lat_lng rename to idx_recipients_lat_lng;
alter policy "infaq_select_public" on public.recipients rename to "recipients_select_public";
alter policy "infaq_insert_editor" on public.recipients rename to "recipients_insert_editor";
alter policy "infaq_update_editor" on public.recipients rename to "recipients_update_editor";
alter policy "infaq_delete_editor" on public.recipients rename to "recipients_delete_editor";

-- ---------- activities ----------
create table public.activities (
  id bigint generated always as identity primary key,
  name text not null check (char_length(trim(name)) between 1 and 120),
  starts_on date,
  ends_on date,
  notes text,
  is_current boolean not null default false,
  created_by uuid default auth.uid() references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint activities_dates_ok
    check (ends_on is null or starts_on is null or ends_on >= starts_on)
);
create unique index activities_one_current on public.activities (is_current) where is_current;
create unique index activities_name_unique on public.activities (lower(trim(name)));
create trigger trg_set_updated_at
  before update on public.activities
  for each row execute function public.set_updated_at();

alter table public.activities enable row level security;

create policy "activities_select_all"
  on public.activities for select
  to anon, authenticated
  using (true);

create policy "activities_insert_admin"
  on public.activities for insert
  to authenticated
  with check ((select private.is_admin()));

create policy "activities_update_admin"
  on public.activities for update
  to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

create policy "activities_delete_admin"
  on public.activities for delete
  to authenticated
  using ((select private.is_admin()));

revoke insert, update, delete, truncate, trigger, references on public.activities from anon;
revoke truncate, trigger, references on public.activities from authenticated;

-- Tukar aktiviti semasa dalam satu langkah (indeks unik membenarkan hanya satu yang semasa).
create or replace function public.set_current_activity(p_id bigint)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not (select private.is_admin()) then
    raise exception 'Hanya admin boleh menukar aktiviti semasa.' using errcode = '42501';
  end if;
  update public.activities set is_current = false where is_current and id <> p_id;
  update public.activities set is_current = true where id = p_id;
  if not found then
    raise exception 'Aktiviti tidak wujud.' using errcode = 'P0002';
  end if;
end;
$$;
revoke all on function public.set_current_activity(bigint) from public, anon;
grant execute on function public.set_current_activity(bigint) to authenticated;

-- ---------- aid_records ----------
create table public.aid_records (
  id bigint generated always as identity primary key,
  activity_id bigint not null references public.activities (id) on delete restrict,
  recipient_id bigint not null references public.recipients (id) on delete cascade,
  aid_type text check (aid_type in ('tunai', 'barang', 'makanan', 'lain')),
  amount_rm numeric(10, 2) check (amount_rm >= 0),
  household_size smallint check (household_size between 1 and 50),
  monthly_income_rm numeric(10, 2) check (monthly_income_rm >= 0),
  housing text check (housing in ('sendiri', 'sewa', 'kampung', 'lain')),
  tags text[] not null default '{}'
    check (tags <@ array['oku', 'warga_emas', 'ibu_tunggal', 'yatim', 'pesakit']::text[]),
  notes text,
  given_at timestamptz not null default now(),
  created_by uuid default auth.uid() references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint aid_records_once_per_activity unique (activity_id, recipient_id)
);
create index idx_aid_records_recipient on public.aid_records (recipient_id);
create trigger trg_set_updated_at
  before update on public.aid_records
  for each row execute function public.set_updated_at();

alter table public.aid_records enable row level security;

create policy "aid_select_editor"
  on public.aid_records for select
  to authenticated
  using ((select private.can_edit()));

create policy "aid_insert_editor"
  on public.aid_records for insert
  to authenticated
  with check ((select private.can_edit()));

create policy "aid_update_editor"
  on public.aid_records for update
  to authenticated
  using ((select private.can_edit()))
  with check ((select private.can_edit()));

create policy "aid_delete_editor"
  on public.aid_records for delete
  to authenticated
  using ((select private.can_edit()));

revoke all on public.aid_records from anon;
revoke truncate, trigger, references on public.aid_records from authenticated;

-- ---------- pindah data lama ----------
insert into public.activities (name, starts_on, ends_on, is_current, created_by)
select 'MohInfaq 2026',
       (min(created_at) at time zone 'Asia/Kuala_Lumpur')::date,
       (max(created_at) at time zone 'Asia/Kuala_Lumpur')::date,
       true,
       null
from public.recipients;

insert into public.aid_records (activity_id, recipient_id, notes, given_at, created_at, created_by)
select a.id, r.id, nullif(trim(r.remark), ''),
       coalesce(r.created_at, now()), coalesce(r.created_at, now()), null
from public.recipients r
cross join (select id from public.activities where name = 'MohInfaq 2026') a;

do $$
begin
  if (select count(*) from public.aid_records)
     <> (select count(*) from public.recipients) then
    raise exception 'Bilangan rekod bantuan tidak sama dengan bilangan penerima.';
  end if;
end;
$$;

-- remark kini dalam aid_records.notes (dan sandaran di atas).
alter table public.recipients drop column remark;

-- ROLLBACK (jalankan manual kalau perlu):
-- alter table public.recipients add column remark text;
-- update public.recipients r set remark = b.remark
--   from private.infaq_locations_backup_20261208 b where b.id = r.id;
-- drop table if exists public.aid_records;
-- drop function if exists public.set_current_activity(bigint);
-- drop table if exists public.activities;
-- alter policy "recipients_select_public" on public.recipients rename to "infaq_select_public";
-- alter policy "recipients_insert_editor" on public.recipients rename to "infaq_insert_editor";
-- alter policy "recipients_update_editor" on public.recipients rename to "infaq_update_editor";
-- alter policy "recipients_delete_editor" on public.recipients rename to "infaq_delete_editor";
-- alter index public.idx_recipients_lat_lng rename to idx_infaq_locations_lat_lng;
-- alter table public.recipients rename constraint recipients_pkey to infaq_locations_pkey;
-- alter table public.recipients rename to infaq_locations;
-- drop function if exists private.is_admin();
-- Sandaran private.infaq_locations_backup_20261208 boleh dibuang selepas semuanya disahkan.
