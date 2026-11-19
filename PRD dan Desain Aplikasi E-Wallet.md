# PRD dan Desain Aplikasi E-Wallet Pribadi — DompetKu (Flutter)

> **Status Dokumen:** Versi 2.0 (Diperbarui sesuai implementasi terkini)  
> **Status Pembangunan:** Fase 1 (MVP), Fase 2 (Otomatisasi Notifikasi & Background Sync), dan Upgrade Desain Eksklusif telah **selesai diimplementasikan & teruji**.

Dokumen ini adalah Product Requirements Document (PRD) sekaligus panduan desain dan arsitektur aktual untuk **DompetKu**, aplikasi Flutter pribadi yang menggabungkan semua e-wallet dalam satu tampilan dompet fisik mewah, bekerja 100% offline, dan dilengkapi sinkronisasi saldo otomatis dari notifikasi Android (termasuk saat aplikasi ditutup).

---

## Ringkasan Produk

Pengguna memiliki banyak e-wallet dan sering bingung memilih saat akan membayar di kasir. DompetKu menyelesaikan masalah tersebut dengan metafora dompet fisik premium: di dalamnya tersusun kartu-kartu bergaya kartu ATM eksklusif — satu kartu untuk setiap e-wallet — lengkap dengan saldo masing-masing. Pengguna membuka aplikasi, melihat seluruh saldo sekaligus, mengetuk kartu pilihan dengan animasi pegas yang halus, dan langsung diarahkan ke aplikasi e-wallet aslinya untuk menyelesaikan pembayaran di sana.

- **Nama aplikasi:** DompetKu (`com.dompetku.dompetku`).
- **Sifat:** Aplikasi pribadi, dipakai sendiri, 100% offline, tanpa backend/server, tidak dipublikasikan untuk umum.
- **Platform utama:** Android, dibangun dengan Flutter 3.29+ (Dart 3.7+). Fitur baca notifikasi otomatis berjalan secara natif di Android melalui `NotificationListenerService`.
- **Dompet bawaan saat pertama dipasang:** DANA, OVO, GoPay, dan ShopeePay (otomatis di-seed saat database dibuat). Pengguna dapat menambah kartu kustom, mengubah detail, dan menghapus dompet sendiri.

---

## Batasan Teknis yang Menentukan Desain Produk

Saldo e-wallet tersimpan di server penyedia masing-masing, bukan di perangkat. Akses API resmi penyedia (standar BI SNAP) hanya diterbitkan untuk mitra perusahaan melalui proses formal, bukan untuk aplikasi pribadi perorangan.

Karena itu, aplikasi ini secara ketat mematuhi **tiga batasan keras**:

1. **Tidak pernah login ke akun e-wallet pengguna**, dan tidak pernah meminta atau menyimpan nomor HP, PIN e-wallet, kata sandi, atau kode OTP dalam bentuk apa pun.
2. **Tidak menarik saldo dari server** DANA, OVO, GoPay, atau ShopeePay.
3. **Tidak memproses pembayaran di dalam aplikasi ini.** Pembayaran tetap dilakukan di aplikasi resmi masing-masing.

Sebagai gantinya, saldo tetap akurat dan praktis melalui tiga mekanisme yang aman:

1. **Input manual & koreksi langsung** — pengguna dapat mencatat top up, pengeluaran, atau menyelaraskan saldo riil (selisih otomatis tercatat sebagai `adjustment`).
2. **Baca notifikasi transaksi real-time & latar belakang (Android, sudah aktif)** — dengan izin *Akses Notifikasi* dari pengguna, layanan Kotlin natif menangkap notifikasi transaksi masuk secara instan pada milidetik pertama, menyimpannya ke antrean persisten lokal lengkap dengan stempel waktu asli (`sbn.postTime`), lalu memperbarui saldo kartu dan riwayat secara otomatis — bahkan jika aplikasi sedang ditutup total atau notifikasi di status bar sudah dihapus.
3. **Deep Link / Android Intent** — tombol **Buka App** meluncurkan aplikasi e-wallet resmi (dengan *fallback* ke Google Play Store jika belum terpasang).

---

## Tujuan dan Ruang Lingkup

### Tujuan

- Melihat saldo seluruh e-wallet dalam satu layar (*Total Vault Balance*) tanpa membuka aplikasi satu per satu.
- Memilih kartu e-wallet dan berpindah ke aplikasi resminya dalam maksimal tiga ketukan (< 10 detik di depan kasir).
- Menjaga saldo tetap mutakhir secara otomatis dari notifikasi transaksi Android dengan waktu kejadian yang presisi, tanpa mengorbankan privasi.
- Memberikan pengalaman visual yang eksklusif, responsif, dan terasa seperti dompet fisik sungguhan.

### Bukan Tujuan

- Menjadi alat pembayaran baru atau menggantikan aplikasi e-wallet resmi.
- Menyinkronkan saldo lewat server pihak ketiga atau API korporasi.
- Aplikasi multi-pengguna, publikasi komersial ke Play Store, atau penyimpanan data ke *cloud*.

### Pengguna

Satu orang: pemilik perangkat yang memakai beberapa e-wallet aktif (DANA, OVO, GoPay, ShopeePay, dan lainnya) dan membutuhkan ringkasan saldo cepat, akurat, dan aman saat bertransaksi sehari-hari. Semua data tersimpan 100% lokal di perangkat tanpa registrasi akun.

---

## Kebutuhan Fungsional

### Fase 1 — MVP (Status: ✅ Selesai)

| Kode | Kebutuhan | Status | Catatan Implementasi |
|---|---|---|---|
| F-01 | Daftar kartu dompet | ✅ Selesai | Tumpukan kartu vertikal bergaya slot dompet fisik dengan animasi pegas halus (`WalletCardStack`) |
| F-02 | Total saldo | ✅ Selesai | Kartu *Total Vault Balance* di bagian atas layar utama, dihitung reaktif dari seluruh kartu |
| F-03 | Sembunyikan saldo | ✅ Selesai | Mode privasi satu ketukan (`••••••••`) yang berlaku konsisten di semua layar & dapat dijadikan default |
| F-04 | Edit saldo manual | ✅ Selesai | Saldo awal mulai dari Rp0; fitur Koreksi Saldo Langsung otomatis menghitung selisih sebagai `adjustment` |
| F-05 | Catat transaksi | ✅ Selesai | Bottom sheet Top Up / Pengeluaran dengan tombol nominal cepat (+10rb s/d +500rb), keterangan, dan pemilih tanggal/waktu |
| F-06 | Riwayat per kartu & gabungan | ✅ Selesai | Daftar riwayat per kartu di Detail Kartu dan layar *Semua Riwayat Transaksi* dengan filter kartu & tipe |
| F-07 | Tambah & edit dompet | ✅ Selesai | 4 template bawaan (DANA, OVO, GoPay, ShopeePay) + kartu kustom dengan 12 pilihan warna dan package/deep link yang bisa diedit |
| F-08 | Hapus dompet | ✅ Selesai | Menghapus kartu beserta seluruh riwayat transaksinya secara *cascade* dengan dialog konfirmasi |
| F-09 | Buka aplikasi asli | ✅ Selesai | Mencoba Deep Link terlebih dahulu, lalu Android Intent package; menampilkan dialog ramah + tautan Play Store jika belum terpasang |
| F-10 | Kunci aplikasi | ✅ Selesai | Layar kunci Vault dengan PIN lokal 4–6 digit (SHA-256 tersalt di `flutter_secure_storage`) dan biometrik (`local_auth`) |

### Fase 2 — Otomatisasi Notifikasi & Background Sync (Status: ✅ Selesai)

| Kode | Kebutuhan | Status | Catatan Implementasi |
|---|---|---|---|
| F-11 | Baca notifikasi transaksi real-time | ✅ Selesai | `NotificationService.kt` (`NotificationListenerService`) terhubung via `EventChannel`; parser regex mengenali nominal Rp, arah transaksi (Top Up / Pengeluaran), dan menyaring promo/OTP |
| F-11b | Antrean latar belakang persisten (*Persistent Background Queue*) | ✅ Selesai | Notifikasi langsung disimpan ke `SharedPreferences` persisten (`dompetku_background_queue`) lengkap dengan stempel waktu asli (`sbn.postTime`) saat aplikasi ditutup atau notifikasi dihapus; otomatis direkonsiliasi saat aplikasi dibuka / *resumed* |
| F-12 | Konfirmasi notifikasi ambigu | ✅ Selesai | Jika nominal terbaca tetapi dompet/jenis transaksi belum pasti, muncul banner kuning & dialog `PendingNotificationDialog` untuk disetujui atau diabaikan — tidak menebak diam-diam |
| F-12b | Simulasi uji notifikasi | ✅ Selesai | Tombol *Uji Coba Simulasi Notifikasi* (+Rp50rb Top Up / -Rp25rb Bayar) di menu Pengaturan untuk pengujian instan |

### Peningkatan Visual & Pengalaman Eksklusif (Status: ✅ Selesai)

| Kode | Kebutuhan | Status | Catatan Implementasi |
|---|---|---|---|
| UX-01 | Layar pembuka eksklusif (*Splash Screen*) | ✅ Selesai | `SplashScreen` bertema *Midnight Sapphire* dengan busur cahaya emas (*Golden Ambient Arc*), animasi *scale & fade* logo 3D, dan transisi *fade* halus ke Lock/Wallet |
| UX-02 | Ikon aplikasi 3D kustom | ✅ Selesai | Ikon dompet kulit 3D biru dongker & emas dipasang di seluruh kepadatan Android (`mipmap-mdpi` s/d `xxxhdpi`), Web (`favicon` & `icons`), header AppBar, Pengaturan, dan Lock Screen |
| UX-03 | Animasi ganti kartu halus & *Haptic Feedback* | ✅ Selesai | Kurva pegas `Cubic(0.22, 1.0, 0.36, 1.0)` (380 ms), kartu terangkat `-12dp` & membesar `1.025x` dengan *halo glow* emas, *Quick Action Bar* (*slide-up*), serta getaran taktil (`HapticFeedback`) |

### Fase 3 — Pelengkap (Status: 📋 Rencana Berikutnya)

| Kode | Kebutuhan | Status | Catatan |
|---|---|---|---|
| F-13 | Widget layar utama | 📋 Rencana | Total saldo dan 2 kartu favorit langsung dari home screen Android |
| F-14 | Ekspor dan cadangan lokal terenkripsi | 📋 Rencana | Ekspor riwayat ke file dan cadangan terenkripsi dengan kata sandi pengguna |

### Di Luar Ruang Lingkup

- Integrasi API resmi penyedia e-wallet (jalur mitra perusahaan / BI SNAP).
- Login otomatis meniru aplikasi asli, penyimpanan PIN/OTP e-wallet, atau *scraping* tidak resmi.
- Transfer antar e-wallet, pembayaran QRIS di dalam aplikasi, backend/server cloud, dan fitur sosial.

---

## Alur Pengguna

### 1. Alur Pembukaan Aplikasi (Splash & Kunci)

1. Pengguna membuka DompetKu; tampil **Splash Screen Eksklusif** (2,5 detik) dengan logo 3D berpendar emas dan transisi *fade*.
2. Jika kunci aplikasi aktif, tampil **Layar Kunci Vault** yang otomatis memicu biometrik (bila diaktifkan) atau meminta PIN lokal 4–6 digit.
3. Setelah terbuka, mesin sinkronisasi langsung merekonsiliasi antrean notifikasi yang masuk selama aplikasi ditutup.

### 2. Alur Utama — Memilih Kartu & Membayar

1. Layar utama menampilkan kartu **Total Vault Balance** dan tumpukan kartu e-wallet.
2. Pengguna mengetuk kartu dengan saldo mencukupi — kartu meluncur naik dengan animasi pegas halus (380 ms), disertai umpan balik getaran ringan dan munculnya **Quick Action Bar** (*Buka App* & *Detail & Riwayat*).
3. Pengguna mengetuk **Buka App** (atau mengetuk kartu kedua kalinya untuk melihat Detail Kartu terlebih dahulu).
4. Aplikasi e-wallet resmi terbuka via Deep Link / Android Intent, dan pembayaran diselesaikan di sana.

### 3. Alur Koreksi Saldo & Catat Transaksi

1. Pengguna membuka Detail Kartu dan mengetuk **Transaksi** atau ikon **Koreksi Saldo**.
2. **Catat Transaksi:** pilih *Pengeluaran* atau *Top Up*, isi nominal (atau ketuk tombol cepat `+Rp10.000` s/d `+Rp500.000`), keterangan opsional, dan tanggal/waktu -> simpan. Saldo dan riwayat diperbarui secara atomik.
3. **Koreksi Saldo Langsung:** masukkan saldo riil saat ini; aplikasi menampilkan pratinjau selisih dan menyimpannya sebagai transaksi bertipe `adjustment` agar riwayat tetap bisa diaudit.

### 4. Alur Tambah / Edit Dompet

1. Pengguna mengetuk tombol **Tambah Kartu** di layar utama.
2. Pilih dari 4 template cepat (DANA, OVO, GoPay, ShopeePay) atau mode **Kustom**.
3. Atur warna kartu (12 pilihan), nama, label samaran dekoratif, nama paket Android, deep link, dan saldo awal (jika > Rp0 otomatis dicatat sebagai transaksi saldo awal).
4. Dalam mode edit, pengguna dapat mengubah seluruh metadata kartu atau menghapus kartu beserta riwayatnya dengan konfirmasi.

### 5. Alur Notifikasi Otomatis (Real-Time & Latar Belakang)

1. Pengguna mengaktifkan izin **Akses Notifikasi Android** melalui menu Pengaturan (atau banner pengingat di layar utama).
2. Saat notifikasi transaksi dari e-wallet masuk ke HP (misal pukul 22:00 WIB):
   - `NotificationService.kt` langsung menangkap judul, isi, nama paket, dan waktu asli (`sbn.postTime`) lalu menyimpannya ke antrean persisten lokal di disk HP — aman meskipun aplikasi ditutup total atau notifikasi langsung dihapus pengguna.
   - Jika aplikasi sedang terbuka di layar, event juga langsung dikirim secara *real-time* via `EventChannel`.
3. `NotificationParser` menyaring promo/diskon/OTP, mengekstrak nominal Rp, mencocokkan paket/nama dompet, dan menentukan tipe (`top_up` atau `expense`):
   - **Pasti (`parsed`):** saldo kartu otomatis disesuaikan, transaksi dicatat dengan sumber `notification` dan waktu asli kejadian (`sbn.postTime`), serta muncul notifikasi *toast* mengambang berbingkai emas.
   - **Ambigu (`ambiguous`):** tidak mengubah saldo secara diam-diam; muncul banner *"Notifikasi Perlu Konfirmasi"* di layar utama untuk disetujui (dengan pilihan dompet & tipe) atau diabaikan.

---

## Layar-Layar Aplikasi

| Layar / Komponen | Isi Utama | Aksi Utama |
|---|---|---|
| **Splash Screen** | Logo 3D dompet, busur emas melengkung, judul `DOMPETKU` & subtitle eksklusif | Transisi otomatis ke Kunci / Dompet |
| **Kunci (Vault)** | Logo 3D berpendar emas, indikator 6 titik PIN, keypad kaca gelap & tombol biometrik | Buka kunci dengan PIN atau biometrik |
| **Dompet (Utama)** | AppBar berlogo 3D + badge `AUTO-SYNC`, kartu *Total Vault Balance*, banner konfirmasi/izin notifikasi, tumpukan kartu interaktif, *Quick Action Bar* | Pilih kartu, Buka App, sembunyikan saldo, tambah kartu |
| **Detail Kartu** | Kartu ATM besar, tombol Buka App, Transaksi, Koreksi Saldo, daftar riwayat kartu | Buka App, catat transaksi, koreksi saldo, edit kartu |
| **Catat Transaksi** | Bottom sheet: pilihan Pengeluaran / Top Up, input nominal + chip cepat, keterangan, pemilih tanggal & jam | Simpan transaksi |
| **Koreksi Saldo** | Bottom sheet: saldo tercatat, input saldo riil, pratinjau selisih otomatis, catatan | Simpan penyesuaian (`adjustment`) |
| **Tambah / Edit Dompet** | Chip template cepat / kustom, pemilih 12 warna, form nama, label samaran, package Android, deep link, saldo awal | Simpan, hapus kartu (mode edit) |
| **Riwayat Semua** | Gabungan seluruh transaksi lintas kartu, filter chip per dompet & per tipe transaksi | Filter, toggle sembunyikan angka |
| **Dialog Konfirmasi Notifikasi** | Cuplikan notifikasi asli, nominal terdeteksi, dropdown pilih kartu, pemilih tipe | Setujui & perbarui saldo, atau Abaikan |
| **Pengaturan** | Kunci aplikasi (PIN & biometrik), sembunyikan saldo default, status & izin Akses Notifikasi Android, simulasi notifikasi, reset template bawaan | Ubah pengaturan, buka izin sistem, uji simulasi |

---

## Desain UI/UX — Edisi Eksklusif (*Luxury Vault*)

### Konsep Visual

Aplikasi mengusung estetika **Dompet Kulit Mewah & Private Banking Vault** yang selaras dengan ikon 3D aplikasi:

- **Latar belakang dompet (`LeatherBackground`):** Gradasi *Midnight Navy* ke *Deep Sapphire Leather* (`#070B14` -> `#0F172A` -> `#131D33`) dengan pendaran emas lembut di bagian atas, garis busur emas melengkung (*Golden Ambient Arc*), dan jahitan dompet emas tipis di sisi kiri-kanan.
- **Aksen warna utama:** *Champagne & Imperial Gold* (`#D4AF37`, `#F6E7B0`, `#997A15`) dipadukan dengan permukaan *dark slate glass* (`#101726`, `#182238`, `#1F2B45`).
- **Tema:** Material 3 dengan mode gelap (*dark theme*) sebagai tampilan tunggal default agar nyaman di mata dan hemat daya di layar OLED.
- **Ikon Aplikasi 3D:** Menggunakan gambar dompet kulit biru dongker beraksen gesper emas dan kartu hitam (`assets/images/app_logo.png`), diterapkan ke seluruh resolusi launcher icon Android (`mdpi` 48px hingga `xxxhdpi` 192px) serta ikon Web.

### Prinsip Desain & Interaksi

- **Saldo adalah pusat perhatian:** Angka saldo berukuran besar (29sp pada kartu, 34sp pada *Total Vault Balance*), tebal, terembos lembut, dengan pemisah ribuan titik (`id_ID`).
- **Fisika animasi halus (*Buttery Smooth*):** Perpindahan kartu menggunakan kurva `Cubic(0.22, 1.0, 0.36, 1.0)` berdurasi 380 ms, kartu terpilih terangkat `-12dp` dengan skala `1.025x` dan *gold rim glow*, sementara kartu di bawahnya bergeser turun mulus.
- **Umpan balik taktil:** Setiap ketukan kartu, tombol aksi, keypad PIN, dan sakelar pengaturan memberikan *Haptic Feedback* halus.
- **Satu tangan & ergonomis:** Tombol aksi utama berukuran tinggi minimal 48–50dp dan berada di area jangkauan ibu jari.
- **Privasi instan:** Mode sembunyikan saldo dapat diaktifkan/dimatikan dengan satu ketukan ikon mata di layar utama, detail kartu, riwayat, atau sebagai pengaturan default.

### Anatomi Satu Kartu (`WalletCardWidget`)

Setiap kartu berukuran tinggi 206dp dengan radius sudut 20dp dan kilau diagonal (*sheen*):

- **Kiri atas:** Badge gelap transparan bertitik emas berisi nama e-wallet dalam huruf kapital tebal.
- **Kanan atas:** Label kecil `EXCLUSIVE` berwarna emas muda dan ikon *contactless* emas.
- **Tengah kiri:** Elemen chip kartu ATM logam emas bergradasi dengan detail jalur sirkuit mikro.
- **Bawah kiri:** Label `SALDO TERSEDIA` (+ indikator titik hijau saat kartu dipilih), nominal saldo Rupiah penuh (contoh: `Rp150.000` atau `••••••••`), dan nomor samaran dekoratif *monospace* (contoh: `•••• 1089`).
- **Kanan bawah (saat terpilih di tumpukan):** Tombol cepat **Buka App** berwarna emas muda.

### Warna Kartu

| Dompet | Warna Kartu (Titik Awal) | Warna Teks | Paket Android Bawaan | Deep Link Bawaan |
|---|---|---|---|---|
| **DANA** | Biru `#108EE9` | Putih | `id.dana` | `dana://` |
| **OVO** | Ungu `#4C3494` | Putih | `ovo.id` | `ovo://` |
| **GoPay** | Teal `#00AED6` | Putih | `com.gojek.app` | `gojek://` |
| **ShopeePay** | Oranye `#EE4D2D` | Putih | `com.shopee.id` | `shopeepay://` |
| **Kustom** | 12 pilihan palet warna (Zamrud, Ruby, Imperial, Onyx, dll.) | Putih | Dapat diisi pengguna | Opsional |

### Tipografi, Format, dan Keadaan Kosong/Galat

- **Font:** Roboto (bawaan sistem Android) untuk performa natif; `monospace` untuk nomor kartu dekoratif.
- **Format nominal:** Awalan `Rp` tanpa desimal dengan pemisah titik (`id_ID`), contoh: `Rp150.000`, `+Rp50.000`, `-Rp25.000`.
- **Format tanggal:** Lokal Indonesia (`id_ID`), contoh: `04 Nov 2026, 22:00`.
- **Belum ada kartu:** Menampilkan ilustrasi ikon kartu berpendar emas dan tombol besar **Tambah Kartu Pertama**.
- **Aplikasi tujuan tidak terpasang:** Dialog ramah menampilkan nama paket dan menawarkan tombol **Buka Play Store** tanpa crash.
- **Izin notifikasi belum aktif:** Banner halus di layar utama dan status badge `BELUM DIIZINKAN` / `AKTIF` di Pengaturan dengan tombol langsung ke pengaturan sistem Android.

---

## Arsitektur Teknis Flutter & Android Natif

### Pilihan Teknologi Aktual

| Kebutuhan | Paket / Teknologi | Alasan |
|---|---|---|
| Framework | Flutter 3.29.x, Dart 3.7.x | Satu basis kode performa tinggi, target utama Android |
| State Management | `flutter_riverpod` (^2.6.1) | Reaktif, terstruktur, mudah diuji tanpa ketergantungan `BuildContext` |
| Database Lokal | `drift` + `drift_flutter` + `sqlite3_flutter_libs` | SQLite relasional type-safe untuk tabel `wallets` & `transactions` dengan foreign key cascade |
| Preferensi Ringan | `shared_preferences` | Menyimpan mode sembunyikan saldo, status kunci, biometrik, dan antrean notifikasi latar belakang |
| Penyimpanan Aman | `flutter_secure_storage` + `crypto` | Menyimpan hash SHA-256 tersalt untuk PIN lokal |
| Biometrik | `local_auth` + `FlutterFragmentActivity` | Autentikasi sidik jari / pemindai wajah resmi Android |
| Buka Aplikasi Lain | `url_launcher` + `android_intent_plus` | Membuka skema deep link, Android package intent, dan Play Store |
| Format & Utilitas | `intl` + `uuid` | Format Rupiah & tanggal `id_ID`, generator UUID v4 |
| Pembaca Notifikasi | `NotificationListenerService` (Kotlin) via `MethodChannel` & `EventChannel` | Layanan natif Android untuk menangkap notifikasi real-time & latar belakang |

Tidak ada backend dan tidak ada akun pengguna. Seluruh data tersimpan lokal di sandbox perangkat.

### Struktur Folder Aktual

```text
assets/
  images/
    app_logo.png                        -> Ikon 3D eksklusif (1024x1024)
    app_logo.jpg
lib/
  main.dart                             -> Inisialisasi locale id_ID, SharedPreferences, ProviderScope, SplashScreen
  app/
    theme.dart                          -> Tema Material 3 gelap & palet Luxury Vault
  core/
    constants.dart                      -> Palet warna, template 4 e-wallet, tipe & sumber transaksi
    crypto_utils.dart                   -> Hash & verifikasi SHA-256 tersalt untuk PIN lokal
    currency_formatter.dart             -> Formatter & parser Rupiah (id_ID) + mode samaran
  data/
    providers.dart                      -> Seluruh Riverpod providers (DB, repo, stream, total saldo, lock)
    db/
      app_database.dart                 -> Skema Drift (Wallets, Transactions), seed awal, transaksi atomik
      app_database.g.dart               -> Kode hasil generate Drift
    repositories/
      wallet_repository.dart            -> CRUD dompet & pengurutan kartu
      transaction_repository.dart       -> Pencatatan transaksi & koreksi saldo langsung
      settings_repository.dart          -> Preferensi privasi, kunci aplikasi, & secure PIN storage
  features/
    splash/
      splash_screen.dart                -> Splash screen eksklusif dengan animasi logo & busur emas
    lock/
      lock_screen.dart                  -> Layar kunci PIN numerik & autentikasi biometrik
    wallet/
      wallet_screen.dart                -> Layar utama dompet, Total Vault Balance, banner notifikasi
      add_edit_wallet_screen.dart       -> Form tambah/edit dompet (template & kustom)
      widgets/
        leather_background.dart         -> Latar Midnight Sapphire Leather, busur emas, jahitan dompet
        wallet_card_stack.dart          -> Tumpukan kartu pegas 380 ms & Quick Action Bar
        wallet_card_widget.dart         -> Kartu ATM realistis (chip emas, sheen, saldo terembos)
        pending_notification_dialog.dart-> Dialog konfirmasi notifikasi ambigu (F-12)
    wallet_detail/
      wallet_detail_screen.dart         -> Detail kartu besar, tombol aksi cepat, & riwayat kartu
    transaction/
      add_transaction_dialog.dart       -> Bottom sheet input Top Up / Pengeluaran + chip nominal cepat
      edit_balance_dialog.dart          -> Bottom sheet koreksi saldo langsung dengan pratinjau selisih
    all_history/
      all_history_screen.dart           -> Riwayat gabungan semua kartu dengan filter dompet & tipe
    settings/
      settings_screen.dart              -> Pengaturan keamanan, privasi, izin notifikasi, & simulasi uji
      set_pin_dialog.dart               -> Dialog atur/ubah PIN lokal 4–6 digit
  platform/
    app_launcher.dart                   -> Peluncur Deep Link, Android Package Intent, & Play Store
    notifications.dart                  -> Bridge MethodChannel & EventChannel ke Android NotificationService
    notification_parser.dart            -> Parser regex nominal Rp, arah transaksi, & filter promo/OTP
    notification_sync_service.dart      -> Mesin sinkronisasi real-time, rekonsiliasi latar belakang, & deduplikasi
android/
  app/src/main/
    AndroidManifest.xml                 -> Izin biometrik, <queries> e-wallet, & service BIND_NOTIFICATION_LISTENER_SERVICE
    kotlin/com/dompetku/dompetku/
      MainActivity.kt                   -> FlutterFragmentActivity + handler MethodChannel & EventChannel
      NotificationService.kt            -> NotificationListenerService + Persistent Background Queue
```

### Model Data (Drift SQLite)

**Tabel `wallets`:**

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | `TEXT` (UUID) | Kunci utama |
| `name` | `TEXT` | Nama tampil, mis. DANA |
| `colorHex` | `TEXT` | Warna kartu dalam format hex |
| `maskedLabel` | `TEXT` | Label samaran dekoratif, mis. `•••• 1089` |
| `androidPackage` | `TEXT` (nullable) | Paket aplikasi tujuan untuk Buka App & pencocokan notifikasi |
| `deepLink` | `TEXT` (nullable) | Skema deep link bila tersedia |
| `balance` | `INTEGER` | Saldo dalam Rupiah bulat (tanpa desimal) |
| `sortOrder` | `INTEGER` | Urutan kartu di tumpukan dompet |
| `createdAt` / `updatedAt` | `INTEGER` | Cap waktu epoch milidetik |

**Tabel `transactions`:**

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | `TEXT` (UUID) | Kunci utama |
| `walletId` | `TEXT` (FK -> `wallets.id`, `ON DELETE CASCADE`) | Relasi ke `wallets` |
| `type` | `TEXT` | `top_up`, `expense`, atau `adjustment` |
| `amount` | `INTEGER` | Nominal Rupiah (untuk `adjustment`, berisi selisih bertanda) |
| `note` | `TEXT` (nullable) | Keterangan singkat transaksi |
| `source` | `TEXT` | `manual` atau `notification` |
| `createdAt` | `INTEGER` | Cap waktu epoch milidetik (untuk notifikasi, menggunakan waktu asli `sbn.postTime`) |

**Aturan Saldo & Audit Trail:** Setiap perubahan pada `wallets.balance` dijalankan dalam satu transaksi database SQLite atomik bersamaan dengan penyisipan satu baris pada `transactions` (`addTransactionAndUpdateBalance` dan `setDirectBalance`), sehingga seluruh perubahan saldo selalu dapat diaudit.

### Membuka Aplikasi E-Wallet Lain (`AppLauncher`)

Urutan percobaan saat tombol **Buka App** ditekan:
1. Jika kartu memiliki `deepLink`, coba buka menggunakan `url_launcher` (`LaunchMode.externalNonBrowserApplication`).
2. Jika gagal atau kosong, buka aplikasi lewat `android_intent_plus` (`ACTION_MAIN` / `CATEGORY_LAUNCHER`) menggunakan `androidPackage` yang tersimpan pada data kartu (dapat diedit pengguna kapan saja).
3. Jika aplikasi tidak terpasang, tampilkan dialog ramah dengan tombol menuju Play Store (`market://details?id=...` dengan fallback web `https://play.google.com/...`).

`AndroidManifest.xml` telah mendeklarasikan `<queries>` untuk skema `dana`, `ovo`, `gojek`, `shopeepay`, `market`, `https`, serta paket `id.dana`, `ovo.id`, `com.gojek.app`, `com.shopee.id`, dan `com.android.vending`.

### Pembaca Notifikasi Transaksi & Antrean Latar Belakang (Android)

- **Layanan Natif (`NotificationService.kt`):** Mewarisi `NotificationListenerService` dengan izin `BIND_NOTIFICATION_LISTENER_SERVICE`. Setiap kali `onNotificationPosted` dipicu oleh sistem Android, judul, isi (`text`, `bigText`, `subText`), nama paket, dan waktu asli (`sbn.postTime`) segera dikunci ke `SharedPreferences` persisten (`dompetku_background_queue`) dan sekaligus diteruskan ke `EventChannel` apabila aplikasi sedang terbuka.
- **Rekonsiliasi Latar Belakang (`NotificationSyncService.dart`):** Saat aplikasi dibuka atau kembali aktif (`AppLifecycleState.resumed`), aplikasi mengambil seluruh antrean notifikasi yang tertangkap saat aplikasi tertutup melalui `MethodChannel` (`getPendingBackgroundNotifications`), memprosesnya dengan stempel waktu asli (`sbn.postTime`), lalu membersihkan item yang sudah diproses (`clearPendingBackgroundNotifications`).
- **Parser & Proteksi (`NotificationParser.dart`):**
  - Filter promo, diskon, voucher, cashback iklan, dan pesan kode OTP agar tidak salah dicatat.
  - Cache deduplikasi 15 detik mencegah pencatatan ganda dari notifikasi yang sama.
  - Kasus ambigu diarahkan ke `pendingNotificationsProvider` untuk konfirmasi pengguna (F-12).

### Keamanan dan Privasi

- Tidak ada kolom kredensial e-wallet di skema database maupun penyimpanan lain.
- `MainActivity` mewarisi `FlutterFragmentActivity` agar `local_auth` (biometrik perangkat) bekerja penuh di Android.
- PIN lokal disimpan sebagai hash SHA-256 tersalt di `flutter_secure_storage`, bukan teks biasa.
- Pembacaan notifikasi dilakukan 100% secara lokal di perangkat; tidak ada teks notifikasi yang dikirim ke internet.

---

## Kebutuhan Non-Fungsional

- **Cepat & Offline-First:** Seluruh data dibaca dari SQLite lokal tanpa panggilan jaringan yang menghalangi layar.
- **Animasi Halus 60 fps:** Transisi kartu 380 ms dan *Splash Screen* dioptimalkan dengan animasi natif Flutter dan aset lokal.
- **Lokal Indonesia (`id_ID`):** Seluruh format Rupiah dan tanggal mengikuti standar Indonesia.
- **Tahan Tutup Aplikasi:** Notifikasi yang tiba saat aplikasi ditutup atau dihapus dari bar notifikasi tetap terselamatkan dengan stempel waktu aslinya.

---

## Roadmap & Status

| Fase | Ruang Lingkup | Status | Hasil |
|---|---|---|---|
| **1 — MVP** | F-01 sampai F-10 | ✅ **Selesai** | Dompet kartu lengkap, saldo manual, koreksi saldo, riwayat per kartu & gabungan, Buka App, kunci PIN & biometrik |
| **2 — Otomatisasi** | F-11, F-11b, F-12, F-12b | ✅ **Selesai** | Auto-sync saldo dari notifikasi Android (real-time & saat aplikasi tertutup dengan waktu asli), konfirmasi ambigu, simulasi uji |
| **2.5 — Polish Eksklusif** | UX-01 sampai UX-03 | ✅ **Selesai** | Splash screen eksklusif, ikon 3D kustom, tema *Midnight Sapphire & Champagne Gold*, animasi pegas halus & haptic |
| **3 — Pelengkap** | F-13, F-14 | 📋 **Rencana** | Widget layar utama Android, ekspor riwayat & cadangan lokal terenkripsi |

---

## Kriteria Penerimaan & Status Verifikasi

Seluruh kriteria penerimaan Fase 1 dan Fase 2 telah diverifikasi melalui kode dan pengujian otomatis:

- ✅ 4 dompet bawaan (DANA, OVO, GoPay, ShopeePay) otomatis di-seed dengan saldo awal Rp0, dan total saldo terhitung akurat.
- ✅ Transaksi Top Up, Pengeluaran, dan Koreksi Saldo Langsung (`adjustment`) memperbarui saldo kartu & total saldo secara atomik serta tercatat di riwayat.
- ✅ Mode sembunyikan saldo menyamarkan seluruh angka nominal di semua layar.
- ✅ Tombol **Buka App** membuka aplikasi e-wallet resmi atau menampilkan tawaran Play Store tanpa crash.
- ✅ Hapus kartu meminta konfirmasi dan menghapus kartu beserta seluruh riwayatnya secara *cascade*.
- ✅ Data persisten lokal di Drift SQLite tetap utuh saat aplikasi ditutup dan dibuka kembali.
- ✅ Kunci aplikasi meminta PIN lokal ter-hash / biometrik bila diaktifkan.
- ✅ Notifikasi e-wallet berhasil di-parse (Top Up, Pengeluaran, filter promo, dan kasus ambigu F-12) serta tersimpan di antrean latar belakang dengan stempel waktu asli (`sbn.postTime`).
- ✅ **Analisis statis (`flutter analyze`):** `No issues found!` (0 error, 0 warning).
- ✅ **Pengujian otomatis (`flutter test`):** 16 dari 16 unit & widget tests lulus 100% (`CurrencyFormatter`, `CryptoUtils`, `AppDatabase` & audit trail, `NotificationParser`, `WalletCardWidget`, dan `SplashScreen`).

---

## Catatan Pengujian di Perangkat Nyata

Satu hal yang tetap perlu diuji langsung di HP Android target:
1. Memverifikasi nama paket Android dan deep link tiap aplikasi e-wallet yang terpasang (dapat diedit langsung di form Edit Kartu jika berbeda, misalnya aplikasi GoPay mandiri vs Gojek).
2. Memberikan izin **Akses Notifikasi** untuk DompetKu di Pengaturan Android lalu menguji notifikasi transaksi asli (termasuk saat DompetKu sedang ditutup) untuk memastikan pola teks dari versi terbaru masing-masing aplikasi e-wallet terbaca akurat.
