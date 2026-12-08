# Katalog item induk

Migrasi: `supabase/migrations/20261208040000_aid_items_catalog.sql` (belum apply).

## 1. Masalah dan keputusan

`aid_package_items` simpan `item_name` dan `unit` sebagai teks bebas, jadi "Beras" dan "beras " boleh pecah dalam ringkasan stok. Keputusan pengguna: wujudkan katalog item induk. Item diurus sendiri (tambah, ubah, arkib), pakej pilih dari katalog, ringkasan stok kumpul ikut item.

- (a) Item yang dipakai pakej atau snapshot tidak boleh dipadam (FK `restrict`); guna arkib (`archived_at`). Item arkib tidak boleh ditambah ke pakej baharu dan dilangkau semasa salin pakej, tetapi kekal dalam pakej dan stok lama.
- Unit tidak boleh ditukar selepas item dipakai (trigger), supaya jumlah tidak campur unit. Nama boleh diubah (ringkasan guna nama semasa katalog).
- Katalog global (bukan per aktiviti). Nama unik `lower(trim(name))`.

### (b) Snapshot vs rujuk terus: CADANGAN SNAPSHOT
Pakej boleh diubah selepas diberi. Kalau rujuk terus, mengubah "Pakej A" hari ini mengubah jumlah stok dan laporan rekod lama. Maka isi pakej disalin ke `aid_record_package_items` (item_id, nama, unit, kuantiti seunit pakej) pada masa pakej ditambah ke rekod. Edit rekod kemudian tidak menyalin semula pakej yang sudah ada (history kekal); hanya pakej baharu disnapshot. Kos: satu jadual dan beberapa baris per rekod; ringkasan masih kumpul ikut `item_id`.

## 2. ERD

```mermaid
erDiagram
  aid_items ||--o{ aid_package_items : "item_id restrict"
  aid_items ||--o{ aid_record_package_items : "item_id restrict"
  aid_packages ||--o{ aid_package_items : "cascade"
  aid_packages ||--o{ aid_record_packages : "restrict"
  aid_records ||--o{ aid_record_packages : "cascade"
  aid_record_packages ||--o{ aid_record_package_items : "cascade (snapshot)"
```

## 3. Jadual

| Jadual | Kelas | Perubahan |
|---|---|---|
| `aid_items` | data induk | BARU: id, name (1-80), unit (check: kg,g,liter,ml,paket,botol,tin,kotak,unit), archived_at, created_at, updated_at. Unik `lower(trim(name))`. |
| `aid_package_items` | konfigurasi | + `item_id` not null FK restrict; buang `item_name`, `unit`. Unik (package_id, item_id). Trigger tolak item arkib. |
| `aid_record_package_items` | transaksi (snapshot) | BARU: PK (aid_record_id, package_id, item_id), item_name, unit, quantity; FK gabungan ke `aid_record_packages` cascade. |

## 4. Matriks RLS

| Jadual | anon | editor | admin |
|---|---|---|---|
| aid_items | tiada | select | select, insert, update, delete |
| aid_package_items | tiada | select | semua (tiada perubahan) |
| aid_record_package_items | tiada | select, insert, delete (melalui RPC) | sama; tiada update |

## 5. RPC

- `set_aid_packages(bigint, jsonb)` (editor): kekalkan pakej sedia ada dengan snapshot asal, kemas kini kuantiti, buang yang tiada dalam senarai, snapshot pakej baharu sahaja.
- `copy_activity_packages(bigint, bigint)` (admin): salin `item_id`; item arkib dilangkau.
- `activity_stock_summary(bigint)`: pulangan kini `(item_id, item_name, unit, total_quantity)`, kumpul ikut `item_id` daripada snapshot. Fungsi di-drop dan dicipta semula (jenis pulangan berubah).
- `activity_package_counts` tidak berubah.

## 6. Pelan migrasi

1. Cipta `aid_items`; sandaran `private.aid_package_items_backup_20261208` (revoke semua).
2. Isi katalog daripada nama berbeza dalam `aid_package_items` (0 baris sekarang), tambah `item_id`, semak tiada NULL, jadikan not null, buang `item_name` dan `unit`.
3. Cipta snapshot dan isi untuk pakej yang sudah diberi (0 baris sekarang).
4. RLS, RPC, grant. Rollback dalam komen di hujung fail.
Risiko: kalau data lama ada unit di luar senarai, insert katalog gagal (migrasi berhenti, tiada kesan). Ketika ditulis, tiada data.

## 7. Kesan pada app

Migrasi memecahkan app lama (lajur `item_name`/`unit` hilang, `activity_stock_summary` bertukar bentuk); deploy bersama.

- `lib/models/aid_package.dart`: tambah kelas `AidItem` (id, name, unit, archivedAt, `isArchived`). `AidPackageItem`: ganti `itemName`/`unit` dengan `itemId` dan `item` (AidItem, dari embed `aid_items(*)`); `label`, `toInsertMap` (hantar `item_id`, tanpa nama/unit), `toUpdateMap` disesuaikan. `kPackageUnits` kekal tetapi mesti sama dengan check DB (tambah ujian). `StockLine`: tambah `itemId`.
- `lib/providers/package_providers.dart`: `forActivity` select `'*, aid_package_items(*, aid_items(*))'`; tambah `AidItemRepository`/`itemsProvider` (senarai, dengan pilihan sertakan arkib), `createItem`, `updateItem`, `archiveItem`/`unarchiveItem`; `_packageError` tambah mesej 23514 (item arkib / unit dikunci) dan 23505 (nama item sudah wujud); invalidate `itemsProvider` dalam controller.
- `lib/providers/aid_providers.dart` (baris 35): embed `aid_packages(*, aid_package_items(*, aid_items(*)))` supaya `describe()` jalan. Papar rekod lama sepatutnya dari snapshot (`aid_record_package_items`) kalau mahu sejarah tepat; sekurang-kurangnya `AidRecordPackage.describe()` pilih sumber ini kemudian.
- `lib/core/app_constants.dart`: tambah `tableAidItems = 'aid_items'`.
- Skrin: `activity_detail_screen.dart` (dialog item pakej: ganti kotak nama dan dropdown unit dengan pemilih item dari katalog, unit paparan sahaja; ringkasan stok guna `itemId`); skrin baharu "Katalog item" untuk admin (senarai, tambah, ubah nama, arkib); pautan menu admin. `aid_form_screen.dart` tiada perubahan logik (hanya guna `describe()`).

## 8. SQL ujian (transaksi rollback, sebagai authenticated)

```sql
begin;
set local role authenticated;
set local request.jwt.claims = '{"sub":"<uuid admin>","role":"authenticated"}';
insert into public.aid_items (name, unit) values ('Beras ujian', 'kg');        -- berjaya
insert into public.aid_items (name, unit) values (' beras UJIAN', 'kg');       -- gagal 23505
-- tambah item ke pakej, beri pada rekod, ubah kuantiti pakej, semak summary tidak berubah
-- update public.aid_items set archived_at = now() where name = 'Beras ujian';
-- insert ke aid_package_items dengan item arkib -> gagal 23514
-- delete from public.aid_items where name = 'Beras ujian' (dipakai) -> gagal 23503
rollback;
-- sebagai anon: select * from public.aid_items -> 0 baris / ditolak
```
