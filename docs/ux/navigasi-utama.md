# Navigasi utama MohInfaq: bar navigasi bawah 5 tab

Status: spesifikasi untuk NAN. Tiada kod diubah. Pakar Maklumat reka jadual katalog item (andaian: wujud, lihat 9).

## 1. Matlamat dan masalah sekarang
- Skrin utama (`ListScreen`) campur header statistik, kad aktiviti semasa, senarai penerima, butang peta dan menu akaun. Aktiviti, pakej dan stok tersembunyi dalam menu avatar > Aktiviti > butiran aktiviti. Peta cuma ikon kecil.
- Pengguna tak tahu "di mana" mereka berada; tugas utama (rekod sumbangan) bercampur dengan "tambah penerima" pada satu FAB.
- Matlamat: 5 destinasi tetap, setiap satu satu tujuan, rekod sumbangan satu ketik dari tab utama.

## 2. Peranan (disahkan dari kod)
Sumber: `UserProfile` (`auth_providers.dart`): `canEdit` = editor atau admin; `isAdmin` = admin. `AuthGuard` (`auth_guard.dart`): belum login = skrin login; login tapi `pending` atau profil tiada = skrin "Menunggu Kelulusan" (teks sedia ada: boleh lihat senarai dan peta). `currentAidRecipientIdsProvider` pulang set kosong jika bukan editor/admin, jadi status "sudah terima" hanya untuk editor/admin. `canEditProvider`, `isAdminProvider` sedia ada. Mesej pakej: "Hanya admin boleh mengurus pakej".

| Peranan | Tab kelihatan | Boleh buat |
|---|---|---|
| anon | Penerima, Laporan (peta sahaja) | Baca penerima, cari, lihat peta (pin satu warna, tiada status). Banner "Log masuk untuk merekod". |
| pending | Sama seperti anon | Sama; banner "Akaun menunggu kelulusan admin" + "Semak semula". Tiada butang tulis. |
| editor | Sumbangan, Penerima, Laporan | Rekod/ubah/padam sumbangan, tambah/ubah penerima, peta ikut status, kad angka, ringkasan stok (baca sahaja). Tiada tab Pakej dan Aktiviti. |
| admin | Semua 5 | Semua, termasuk urus pakej, item, aktiviti, tetapkan semasa, stok. |

Peraturan: tab yang tiada akses DISORO (bukan dikelabu). Deep link ke skrin terhad tetap lalu `AuthGuard` (`adminOnly` untuk Pakej/Aktiviti). RLS tetap penentu sebenar. Tab awal: editor/admin = Sumbangan; anon/pending = Penerima. Bila peranan berubah (login/keluar/lulus), bar dibina semula dan indeks dikunci ke tab sah (jatuh ke tab pertama).
Keputusan pengguna (2026-12-08): editor nampak ringkasan stok dalam tab Laporan, baca sahaja (RLS katalog dan snapshot membenarkan baca untuk editor/admin).

## 3. Peta tapak
Bar bawah `NavigationBar` M3, ikon + label satu perkataan.

| Tab | Ikon | Skrin akar | Skrin dalam (ditolak ke Navigator tab) |
|---|---|---|---|
| Sumbangan | volunteer_activism | `HomeTabScreen` (BARU) | `/add` Cari penerima, `/aid` Borang bantuan, `/recipient/new` (dari carian bila tiada padanan) |
| Penerima | people | `ListScreen` (diubah) | `/detail`, `/edit`, `/recipient/new` |
| Pakej | inventory_2 | `PackagesTabScreen` (BARU, 2 bahagian) | borang pakej, borang item, salin pakej |
| Aktiviti | event | `ActivitiesScreen` (sedia ada) | `ActivityDetailScreen` (dipermudah), `ActivityFormScreen` |
| Laporan | bar_chart | `ReportTabScreen` (BARU) | `/detail` (dari pin) |

Menu akaun (`AccountMenu`) kekal di AppBar setiap tab akar (log masuk/keluar, peranan); item "Aktiviti" dibuang daripada menu kerana sudah jadi tab.

## 4. Skrin
Empat keadaan (memuatkan skeleton, kosong dengan tindakan, ralat dengan "Cuba lagi", ada data) wajib setiap senarai; guna `EmptyState`, `Skeleton`, `AppLoading`. Tarik untuk muat semula pada semua senarai. Sasaran sentuh 48 dp.

### 4.1 Sumbangan (editor, admin)
AppBar: "Sumbangan" + `AccountMenu`. Susunan:
1. Kad aktiviti semasa (ubah suai `_CurrentActivityCard`): nama, tarikh. Admin: ketik buka tab Aktiviti. Editor: bukan ketikan.
2. Kad angka 3 ikut `_stats` sedia ada (Penerima, Terima, Berulang) dalam aktiviti semasa; ketik "Terima" tapis senarai bawah.
3. Butang utama penuh lebar "Rekod sumbangan" (FilledButton) -> `/add` (aliran sedia ada: cari penerima -> borang bantuan).
4. "Sumbangan terkini": senarai rekod dalam aktiviti semasa (nama penerima, pakej/jenis, masa relatif guna `relative_time.dart`), paling baru dahulu, 20 baris + "Lihat semua". Ketik baris -> `/detail` penerima. Perlu provider baru (`recentAidProvider(activityId)`) atau guna `aidHistoryProvider`; lihat 9.
Kosong: "Belum ada sumbangan dalam aktiviti ini" + butang Rekod sumbangan. Tiada aktiviti semasa: "Tiada aktiviti semasa" + (admin) butang ke tab Aktiviti; (editor) "Minta admin tetapkan aktiviti semasa" dan butang Rekod dilumpuhkan.
Tiada FAB lain; FAB lama "Tambah" dibuang.

### 4.2 Penerima (semua peranan)
`ListScreen` sedia ada tanpa header besar, kad aktiviti semasa dan butang peta. AppBar "Penerima" + `AccountMenu`. Susunan: carian (sedia ada), kiraan "N penerima", senarai `RecipientCard` (lencana "Sudah terima" hanya editor/admin). Butang "Tambah" (FAB atau ikon AppBar) -> `/recipient/new`, hanya `canEdit`; anon nampak banner log masuk. Ketik baris -> `/detail` (sejarah bantuan, `_AidHistory`, kekal). Kekalkan teks carian dan skrol bila tukar tab.

### 4.3 Pakej (admin)
AppBar "Pakej". `SegmentedButton` dua bahagian: **Pakej** | **Item**.
- Pakej: pemilih aktiviti (dropdown, lalai aktiviti semasa; pilihan dikongsi dengan Laporan lewat `selectedActivityIdProvider`, 6). Senarai `_PackageCard` (dari `ActivityDetailScreen`, dialih ke widget awam `package_card.dart`): nama, item (`AidPackageItem.label`), kiraan diberi. Tindakan: "Pakej baharu", "Salin dari aktiviti lain", ubah, arkib (bukan padam; dialog sebut nama; pakej sudah digunakan hanya boleh diarkib, mesej 23503 sedia ada). Pilih item dari katalog (bukan taip bebas); kuantiti + unit lalai dari item, unit boleh dibatalkan per pakej.
- Item: katalog induk. Senarai (nama, unit lalai), carian, "Item baharu", ubah, arkib. Nama unik (tanpa beza huruf); item diarkib tidak muncul dalam pemilih tapi kekal pada pakej lama. Dialog arkib sebut nama dan bilangan pakej yang guna.
Kosong: "Belum ada pakej dalam <aktiviti>" / "Belum ada item. Tambah item dahulu sebelum buat pakej" (butang bertukar ke bahagian Item).

### 4.4 Aktiviti (admin)
`ActivitiesScreen` sedia ada tanpa perubahan besar: senarai kad, lencana "Semasa", FAB "Aktiviti baharu" -> `ActivityFormScreen`. Ketik kad -> `ActivityDetailScreen` yang dipermudah: maklumat, "Jadikan aktiviti semasa" (dialog sedia ada), Ubah, Padam (dialog sebut nama), pautan "Urus pakej aktiviti ini" (tukar ke tab Pakej dengan aktiviti itu dipilih). Bahagian Pakej dan Ringkasan stok dibuang dari skrin ini (pindah ke 4.3 dan 4.5).

### 4.5 Laporan (semua; kandungan ikut peranan)
AppBar "Laporan". Atas: pemilih aktiviti (editor/admin; lalai semasa; anon/pending tiada pemilih). Kemudian kad angka (editor/admin): penerima, sudah terima, belum terima, berulang; setiap angka boleh diketik (tapis pin). Peta (`MapScreen` diekstrak jadi `MapView` tanpa Scaffold): pin ikut aktiviti dipilih: hijau = sudah terima, jingga = belum, kelabu = tiada koordinat tidak dipaparkan; legenda + ikon (jangan warna sahaja), kluster `MapCluster` sedia ada, ketik pin -> `_PinSheet` (Butiran, Arah, Panggil). Anon/pending: pin satu warna, tiada kad angka. Bawah (editor dan admin, baca sahaja): "Ringkasan stok" = `stockSummaryProvider(aktivitiDipilih)` + "Pakej diberi" (`packageCountsProvider`), logik dialih dari `ActivityDetailScreen`.
Penggunaan status bagi aktiviti bukan semasa memerlukan `aidRecipientIdsProvider(id)` (sedia ada) dan bukan `currentAidRecipientIdsProvider`.

## 5. Aliran utama: rekod sumbangan
1. Tab Sumbangan > "Rekod sumbangan". 2. Cari penerima; padanan -> `/aid`; tiada -> "Tambah penerima baharu" -> borang penerima -> `/aid`. 3. Isi borang bantuan, Simpan. 4. Kembali ke tab Sumbangan (pop ke akar tab), senarai terkini dimuat semula, snackbar "Sumbangan direkod".

## 6. Keadaan setiap tab dan router
Router sedia ada ialah `Navigator` 1.0 `onGenerateRoute` (tiada go_router). TIADA pakej baru diperlukan.
- Fail BARU `main_shell.dart`: `Scaffold` + `NavigationBar` + `IndexedStack`; setiap tab dibalut `Navigator` sendiri dengan `GlobalKey<NavigatorState>` dan `onGenerateRoute: AppRouter.onGenerateRoute` (tab cuma beza `initialRoute`/akar). Skrol, carian dan timbunan skrin setiap tab kekal.
- `MaterialApp` `initialRoute` kekal `/`, `AppRoutes.list` bina `MainShell` (bukan `ListScreen`). Laluan lama `/map` dan `/activities` dikekalkan sebagai alias yang memilih tab Laporan dan Aktiviti (untuk pautan lama).
- Login (`/login`) dan `_notFound` ditolak pada root navigator (`rootNavigator: true`), tanpa bar bawah.
- Ketik tab aktif: `popUntil(isFirst)` dan skrol akar ke atas. Butang kembali Android (`PopScope`): pop dalam tab; di akar tab bukan utama -> ke tab pertama; di akar tab pertama -> keluar.
- `selectedActivityIdProvider` (StateProvider, null = aktiviti semasa) dikongsi Pakej dan Laporan; ditetapkan semula bila aktiviti semasa berubah.
- Skrin dalam yang hanya perlu di satu tab: borang dibuka dengan `Navigator.of(context)` (nested), bukan root.

## 7. Glosari
Sumbangan = rekod bantuan yang diberi (istilah UI; "bantuan" kekal dalam nama kod dan teks "Sejarah bantuan" ditukar jadi "Sejarah sumbangan"). Penerima. Pakej = set item untuk satu aktiviti. Item = barang dalam katalog (nama + unit lalai). Aktiviti = program/musim; "Aktiviti semasa" = satu sahaja. Arkib = sorok, bukan padam. Ayat besar huruf pertama sahaja ("Rekod sumbangan").

## 8. Pemetaan skrin sedia ada (tiada yang yatim)
| Fail | Nasib |
|---|---|
| `list_screen.dart` | DIUBAH: jadi tab Penerima; `_HomeHeader`, `_CurrentActivityCard`, `_stats`, ikon peta dipindah ke `HomeTabScreen` |
| `recipient_search_screen.dart` | KEKAL, dibuka dari tab Sumbangan (`/add`) |
| `aid_form_screen.dart` | KEKAL (`/aid`); selepas simpan pop ke akar tab |
| `recipient_form_screen.dart` | KEKAL; dari Penerima (`/recipient/new`, `/edit`) dan dari carian |
| `detail_screen.dart` | KEKAL; dari Penerima, Sumbangan terkini, pin peta |
| `map_screen.dart` | DIUBAH: ekstrak `MapView` ke dalam tab Laporan; skrin sendirian dibuang (laluan `/map` = alias) |
| `activities_screen.dart` | KEKAL jadi tab Aktiviti; buang butang masuk dari menu avatar |
| `activity_form_screen.dart` | KEKAL |
| `activity_detail_screen.dart` | DIUBAH: bahagian pakej dan stok dialih ke tab Pakej dan Laporan; dialog salin/pakej baharu dipindah |
| `login_screen.dart`, `register_screen.dart` | KEKAL (root navigator) |
| `widgets/account_menu.dart` | DIUBAH: buang item Aktiviti |
| `widgets/auth_guard.dart` | KEKAL; guna di dalam tab (bukan membalut bar) |
| `core/app_router.dart` | DIUBAH: `/` -> `MainShell`, alias `/map`, `/activities` |
| `core/app_constants.dart`, tema, `skeleton`, `empty_state`, `recipient_card`, `mini_map` | KEKAL |

Fail BARU: `lib/screens/main_shell.dart`, `lib/screens/home_tab_screen.dart`, `lib/screens/packages_tab_screen.dart`, `lib/screens/item_form_screen.dart`, `lib/screens/package_form_screen.dart` (jika dialog sedia ada dipindah), `lib/screens/report_tab_screen.dart`, `lib/widgets/package_card.dart`, `lib/widgets/map_view.dart`, `lib/providers/item_providers.dart` (katalog), `lib/providers/navigation_providers.dart` (`selectedActivityIdProvider`, indeks tab). Tiada fail dibuang sepenuhnya; tiada pakej baru.

## 9. Keperluan data (serah Pakar Maklumat)
Sudah dilaksana (migrasi 20261208040000, lihat docs/data/katalog-item.md): katalog `aid_items` (nama unik, `unit`, `archived_at`); `aid_package_items.item_id`; isi pakej semasa diberi disimpan sebagai snapshot dalam `aid_record_package_items`. Sumbangan terkini ikut aktiviti: provider dari DIN. Editor boleh baca stok (keputusan pengguna).

## 10. Semakan terima (simulator, 360x640, teks x1.3)
- [ ] Admin nampak 5 tab; editor 3 (Sumbangan, Penerima, Laporan); anon dan pending 2 (Penerima, Laporan); tiada tab dikelabu.
- [ ] Dari tab Sumbangan, "Rekod sumbangan" dalam satu ketik; selepas simpan kembali ke Sumbangan dan senarai terkini bertambah.
- [ ] Tab Sumbangan tanpa aktiviti semasa: mesej betul, butang rekod dilumpuhkan untuk editor.
- [ ] Carian Penerima dan skrol kekal selepas tukar tab dan balik; ketik tab aktif kembali ke akar.
- [ ] Butang kembali Android ikut 6.
- [ ] Pakej: pilih item dari katalog; item diarkib tidak muncul dalam pemilih; pakej guna diarkib, bukan dipadam; dialog sebut nama.
- [ ] Aktiviti: jadikan semasa, ubah, padam; "Urus pakej" buka Pakej dengan aktiviti betul.
- [ ] Laporan: tukar aktiviti, warna pin dan kad angka berubah serentak; legenda ada ikon; anon tiada status.
- [ ] Log keluar semasa di tab admin: bar dibina semula, tiada ralat indeks.
- [ ] Setiap senarai ada empat keadaan; sasaran sentuh 48 dp; semua teks BM ikut glosari; `flutter analyze` bersih.
