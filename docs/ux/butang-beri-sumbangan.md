# Butang "Beri sumbangan" dan aliran sumbangan

Status: spesifikasi untuk NAN. Tiada kod diubah. Andaian: Pakar Maklumat sediakan jadual item rekod (snapshot) dan satu RPC simpan (lihat 8). Mengganti butang "Rekod sumbangan" dalam `docs/ux/navigasi-utama.md` 4.1 butir 3.

## 1. Matlamat
Rekod sumbangan sekarang: Cari -> borang panjang (jenis, RM, pakej, isi rumah, tag...). Terlalu banyak medan wajib dilihat. Matlamat: penerima sedia ada siap dalam 4 ketik (Beri sumbangan, pilih penerima, tambah satu pakej/item, Simpan). Butiran lain pilihan dan tidak menghalang simpan.

## 2. Peranan
| Peranan | Nampak | Buat |
|---|---|---|
| anon, pending | tab Sumbangan tiada | tiada |
| editor | butang | beri/ubah sumbangan, tambah penerima baru. Pada butang kelabu: teks sahaja "Minta admin ubah tarikh aktiviti". |
| admin | butang | semua editor + pautan "Ubah tarikh aktiviti" |

## 3. Butang di tab Sumbangan (`HomeTabScreen`)
`FilledButton.icon` penuh lebar, tinggi 64 dp, ikon `volunteer_activism`, label "Beri sumbangan", gaya `titleMedium` tebal. Sama kedudukan (selepas kad angka). Teks sebab di bawah butang (`bodySmall`).

Hari ini = tarikh tempatan peranti, tanpa jam (bandingkan `DateUtils.dateOnly`). Aktiviti = `currentActivityProvider`.

| Keadaan | Butang | Sebab (di bawah butang) |
|---|---|---|
| Tiada aktiviti semasa | kelabu (`onPressed: null`) | "Tiada aktiviti semasa" |
| `starts_on` ada dan hari ini < `starts_on` | kelabu | "Aktiviti belum bermula. Bermula <tarikh>" |
| `ends_on` ada dan hari ini > `ends_on` | kelabu | "Aktiviti sudah tamat pada <tarikh>" |
| `starts_on` kosong atau <= hari ini, dan `ends_on` kosong atau >= hari ini | aktif | tiada |

`ends_on` hari ini masih aktif (inklusif). `starts_on` kosong dianggap sudah mula. Tarikh guna `formatDateBm`.
Pautan di bawah sebab bila kelabu kerana tarikh: admin nampak `TextButton` "Ubah tarikh aktiviti" -> `ActivityFormScreen` aktiviti itu. Bila tiada aktiviti semasa: admin "Tetapkan aktiviti semasa" -> tab Aktiviti (teks sedia ada). Editor: "Minta admin tetapkan aktiviti semasa".
Butang kelabu mesti ada `Semantics(label)` yang menyebut sebab. Senarai "Sumbangan terkini" kekal dipaparkan walau butang kelabu.

## 4. Skrin dan laluan
| Skrin | Laluan | Perubahan |
|---|---|---|
| Pilih penerima | `/add` (`RecipientSearchScreen`) | tajuk "Pilih penerima"; ketik baris: `push` (bukan ganti) supaya kembali ke carian |
| Penerima baru | `/recipient/new` | dibuka dari carian, pulang `Recipient` lewat `Navigator.pop(result)`; tidak lagi `pushReplacement` ke `/aid` |
| Sumbangan | `/aid` (`AidFormScreen`, ditulis semula) | satu skrin untuk baru dan ubah |
| Pilih item | bottom sheet dalam `/aid` | baru |

### 4.1 Pilih penerima
Susunan: carian (autofocus, `autocorrect: false`, nama atau telefon, seperti sedia ada); kiraan "N penerima"; senarai `RecipientCard`; bar bawah tetap "Penerima baru" (tetap kelihatan di atas papan kekunci).
- Baris yang sudah terima dalam aktiviti ini: lencana "Sudah terima" (sedia ada), dan baris kedua "Ketik untuk ubah". Disusun selepas yang belum terima bila carian kosong.
- Carian tiada padanan: `EmptyState` "Tiada padanan" + butang "Tambah '<teks>' sebagai penerima baru" (isi nama atau telefon dalam borang penerima).
- Empat keadaan: skeleton, kosong ("Belum ada penerima"), ralat + "Cuba lagi", data.
- Fungsi tunggal `_open(Recipient r)`: jika `r.id` dalam `currentAidRecipientIdsProvider` -> ambil rekod (lihat 8) lalu buka `/aid` mod ubah; jika tidak -> `/aid` mod baru.

### 4.2 Penerima baru (tanpa keluar aliran)
`RecipientFormScreen` dibuka dari carian dengan `AppBar` "Penerima baru". Selepas simpan: snackbar "Penerima disimpan" lalu `pop(Recipient)`; carian terus `_open(r)` (mod baru). Dialog pendua "Mungkin sudah wujud" kekal; "Guna sedia ada" -> `pop(existing)` dan lalu `_open` (jika sudah terima, terus mod ubah). Batal borang -> kembali ke carian, aliran tidak hilang. Butang kembali dari `/aid` ke carian dengan teks carian dikekalkan.

### 4.3 Sumbangan (`/aid`)
AppBar: "Beri sumbangan" (mod baru) atau "Ubah sumbangan" (mod ubah). Susunan:
1. Kad penerima (nama, telefon) + nama aktiviti. Mod ubah: spanduk maklumat "Sudah terima pada <tarikh>. Anda sedang mengubah sumbangan sedia ada."
2. **Pakej**: senarai pakej aktiviti (nama, ringkasan item, `_Stepper` sedia ada; 0 = tidak dipilih). Ketik "+" sekali = 1. Tiada pakej: teks "Aktiviti ini belum ada pakej" (bukan penghalang; item masih boleh).
3. **Item**: butang `OutlinedButton` "Tambah item" -> bottom sheet: carian, senarai katalog (nama + unit, item arkib tidak keluar, item yang sudah dipilih ditanda), ketik item = tambah dengan bilangan 1 dan sheet tutup. Baris dipilih: nama, unit, `_Stepper` (min 1, ketik ikon buang `Icons.close` untuk keluarkan, label semantik "Buang <item>"). Katalog kosong: "Belum ada item. Minta admin tambah item dahulu."
4. **Butiran lain (pilihan)**: `ExpansionTile` tertutup. Isi: Jumlah (RM), Tarikh diberi (lalai hari ini), Bilangan isi rumah, Pendapatan bulanan (RM), Jenis rumah, Tag, Catatan. Medan sedia ada dikekalkan. Mod ubah: terbuka jika mana-mana ada nilai.
5. Bar bawah tetap: `FilledButton` "Simpan" (spinner semasa simpan, elak ketik berganda).

Jenis bantuan dibuang daripada UI; ditetapkan automatik: ada pakej -> `pakej`; item sahaja -> `barang`; RM sahaja -> `tunai`.
Pengesahan Simpan: sekurang-kurangnya satu pakej, satu item atau RM > 0; jika tiada: ralat di bawah bahagian Pakej "Pilih pakej, tambah item atau isi jumlah RM". Selain itu tiada medan wajib; isi rumah dan pendapatan jika diisi mesti nombor sah.
Selepas simpan: `popUntil` akar tab Sumbangan, snackbar "Sumbangan disimpan" (ubah: "Sumbangan dikemas kini"), invalidate `activityRecentAidProvider`, `aidRecipientIdsProvider`, `aidCountsProvider`, stok. Keluar dengan perubahan: dialog "Buang perubahan?" sedia ada.
Mod ubah: item snapshot sedia ada dipaparkan dalam senarai Item dan Pakej (bilangan boleh diubah atau dibuang). Padam sumbangan: ikon tong sampah di AppBar (dialog sebut nama penerima: "Sumbangan kepada '<nama>' akan dipadam", butang merah "Padam"), kekal fungsi sedia ada.
Ralat simpan: snackbar "Gagal menyimpan. <friendlyError>" dan data skrin kekal. Ralat 23505 (penerima sudah terima, contoh dua peranti serentak): dialog "Penerima ini baru sahaja menerima sumbangan" + "Ubah sumbangan itu" (muat rekod, kekal skrin, ubah ke mod ubah) / "Batal".
Pakej/katalog gagal muat: spanduk sedia ada + "Cuba lagi". Teks x1.3 pada 360x640: baris stepper bertukar ke dua baris (nama atas, stepper bawah).

## 5. Aliran lengkap
**A. Penerima sedia ada (4 ketik)**: tab Sumbangan -> (1) "Beri sumbangan" -> (2) ketik penerima dalam senarai (atau taip dulu, bukan ketikan) -> (3) "+" pada satu pakej -> (4) "Simpan" -> kembali ke tab, snackbar, baris baharu di "Sumbangan terkini". Dengan item katalog: ketik "Tambah item", ketik item = 5 ketik; had 4 untuk pakej sahaja diterima.
**B. Penerima baru**: (1) Beri sumbangan -> (2) "Penerima baru" -> isi nama, telefon, alamat, lokasi, "Simpan" -> terus ke Sumbangan (mod baru) -> pilih pakej/item -> Simpan. Pendua dikesan -> "Guna sedia ada" -> kes A atau C.
**C. Sudah terima**: (1) Beri sumbangan -> (2) ketik penerima berlencana "Sudah terima" -> Sumbangan mod ubah dengan spanduk dan nilai sedia ada -> ubah pakej/item/butiran -> "Simpan" -> snackbar "Sumbangan dikemas kini". Tiada sumbangan kedua dibuat.

## 6. Glosari
sumbangan = rekod bantuan yang diberi (ganti "bantuan" pada teks UI); penerima; pakej; item; aktiviti semasa; "Sudah terima"; "Beri sumbangan" (butang); "Ubah sumbangan".

## 7. Semakan terima
- [ ] Butang aktif tepat pada `starts_on` dan `ends_on`; kelabu sehari sebelum dan sehari selepas; `ends_on` kosong sentiasa aktif
- [ ] 3 sebab kelabu betul; admin nampak pautan, editor tidak
- [ ] Kes A: 4 ketik, tanpa medan wajib; Kes B: tanpa keluar aliran; Kes C: rekod dimuat, tiada rekod kedua dalam DB
- [ ] Simpan kosong (tiada pakej, item, RM) ditolak dengan mesej; RM sahaja diterima
- [ ] Kembali dari `/aid` ke carian dengan teks dikekalkan; selepas simpan kembali ke tab Sumbangan
- [ ] Empat keadaan carian; sasaran 48 dp; 360x640 teks x1.3 tiada teks terpotong
- [ ] Ralat 23505 ditangani dengan dialog

## 8. Keperluan data (serah kepada Pakar Maklumat)
- RPC simpan menerima: `activity_id`, `recipient_id`, `record_id` (null = baru), pakej+bilangan, item+bilangan, butiran pilihan; pulang `aid_records.id`. Mod baru dan ubah: upsert atas (`activity_id`, `recipient_id`), jangan pulang 23505 kepada klien selagi boleh; kembalikan kod ralat jelas jika bertentangan.
- RPC atau view: ambil rekod penerima dalam aktiviti (lengkap dengan pakej dan item snapshot) -> `aidRecordFor(activityId, recipientId)`.
- Cadangan: RPC tolak simpan baru bila hari ini di luar `starts_on..ends_on` aktiviti (kod ralat jelas, mesej UI "Aktiviti tidak aktif"); ubah rekod sedia ada kekal dibenarkan.
- `aid_type` diisi oleh RPC ikut peraturan 4.3 (kolum `aid_type` sedia ada kekal).

## 9. Dibuang
Butang "Rekod sumbangan"; medan "Jenis bantuan"; `pushReplacement` dari carian dan borang penerima ke `/aid`; pemilih pakej wajib (sekarang pakej atau item atau RM).
