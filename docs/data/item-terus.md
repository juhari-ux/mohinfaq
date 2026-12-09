# Item terus dalam sumbangan

Migrasi: `supabase/migrations/20261209000000_aid_record_items.sql` (belum apply; perlu 20261208030000 dan 20261208040000 sudah apply).

## 1. Keputusan

Butang "Beri sumbangan": satu sumbangan boleh ada pakej DAN/ATAU item katalog terus (cth 2 x Pakej A + 3 kg gula). Item terus disnapshot (nama, unit) seperti `aid_record_package_items`. Satu RPC `save_aid_record` simpan rekod, pakej dan item dalam satu transaksi (cipta atau ubah), menggantikan aliran insert + `set_aid_packages` + padam bila gagal.

## 2. ERD

```mermaid
erDiagram
  aid_records ||--o{ aid_record_packages : "cascade"
  aid_records ||--o{ aid_record_items : "cascade"
  aid_items ||--o{ aid_record_items : "item_id restrict"
  aid_record_packages ||--o{ aid_record_package_items : "snapshot"
```

## 3. Jadual `aid_record_items` (transaksi)

PK (aid_record_id, item_id): satu item sekali per rekod (kuantiti dicantum). Lajur: `item_name`, `unit` (snapshot), `quantity numeric(10,2) > 0`, `created_at`. Trigger sedia ada tolak item arkib baharu; kunci unit item meliputi jadual ini juga.
Item yang sudah ada pada rekod semasa ubah: hanya kuantiti dikemas kini, snapshot asal kekal. Item baharu: snapshot nama/unit katalog semasa.

## 4. Matriks RLS

| Jadual | anon | editor | admin |
|---|---|---|---|
| aid_record_items | tiada | select, insert, delete, update (lajur `quantity` sahaja) | sama |

## 5. RPC

`save_aid_record(p_record_id bigint, p_record jsonb, p_packages jsonb, p_items jsonb) returns bigint` (invoker, editor/admin).
- `p_record_id` null = cipta (perlu `activity_id`, `recipient_id` dalam `p_record`); lain = ubah (kedua-duanya diabaikan).
- `p_record`: aid_type, amount_rm, household_size, monthly_income_rm, housing, tags, notes, given_at.
- `p_packages` `[{package_id, quantity}]`, `p_items` `[{item_id, quantity}]`. Panggil `set_aid_packages` di dalam, jadi snapshot pakej kekal logik sama.
- Item tidak wujud: 23503; tiada kebenaran: 42501; rekod tiada: P0002. Ralat apa pun batalkan semuanya, jadi app tidak perlu padam rekod.
- **aid_type**: ada pakej (termasuk campuran) = `pakej`; hanya item = `barang`; tiada kedua-duanya = nilai `p_record`. Tiada nilai check baharu. Campuran dikenali dengan melihat jadual anak, bukan aid_type.
- `activity_stock_summary`: gabung `aid_record_package_items` x kuantiti pakej dengan `aid_record_items`, kumpul ikut `item_id`. Tandatangan sama.

## 6. Cadangan: semakan tarikh aktiviti

**Cadangan: kuatkuasa dalam DB**, untuk rekod BARU oleh editor sahaja, admin dikecualikan (trigger `before insert` pada `aid_records`; sudah ditulis dalam migrasi tetapi dikomen, aktifkan bila setuju).
Alasan: app hanya mengawal butang, tetapi editor boleh panggil API terus dengan token sendiri; trigger meliputi semua laluan (RPC dan insert langsung) dan tarikh dikira ikut waktu Malaysia di satu tempat. Ubah rekod sedia ada tidak disekat supaya pembetulan selepas aktiviti tamat masih boleh. App tetap lumpuhkan butang (UX) dan papar mesej 23514 "Aktiviti ini tidak sedang berjalan." Kesan sampingan: aktiviti dengan `starts_on` kosong dianggap sudah bermula; `ends_on` kosong = sentiasa dibuka.

## 7. Pelan migrasi

Tambah sahaja: jadual, trigger, polisi, RPC baharu, `create or replace` untuk `activity_stock_summary` dan fungsi kunci unit. Tiada pemindahan data dan tiada sandaran diperlukan. Rollback dalam komen di hujung fail.

## 8. Kesan pada app

- `lib/core/app_constants.dart`: `tableAidRecordItems = 'aid_record_items'`, nama RPC `save_aid_record`.
- Model: kelas `AidRecordItem` (itemId, itemName, unit, quantity); `AidRecord` tambah `items`; `aid_providers.dart` embed `aid_record_items(*)` dalam select.
- Repository: `save(...)` panggil RPC `save_aid_record` dengan `p_record_id`, medan rekod, pakej dan item; buang aliran insert + `set_aid_packages` + padam rekod bila gagal. Petakan 23503/23514/42501 kepada mesej BM.
- Skrin "Beri sumbangan" (NAN): pilih pakej (bilangan) dan/atau item katalog (kuantiti, unit paparan sahaja, item arkib disorok); papar sumbangan dari snapshot. Butang aktif ikut `starts_on`/`ends_on` (hari ini waktu Malaysia).
- Ringkasan stok: tiada perubahan bentuk; kini termasuk item terus.

## 9. SQL ujian (transaksi rollback, sebagai authenticated)

```sql
begin;
set local role authenticated;
set local request.jwt.claims = '{"sub":"<uuid editor>","role":"authenticated"}';
select public.save_aid_record(null,
  '{"activity_id":<id>,"recipient_id":<id>,"notes":"ujian"}',
  '[{"package_id":<pkg>,"quantity":2}]', '[{"item_id":<item>,"quantity":3}]');   -- aid_type 'pakej'
-- hanya item -> 'barang'; ubah dengan p_record_id: kuantiti berubah, snapshot kekal
-- item_id palsu -> gagal 23503 dan rekod tidak wujud; item arkib -> 23514
-- select * from public.activity_stock_summary(<id>);  -- jumlah pakej + item terus
-- update public.aid_record_items set item_name = 'x' ...  -> ditolak (hanya quantity)
rollback;
-- sebagai anon: select * from public.aid_record_items -> ditolak; rpc -> ditolak
```
