# 🪙 DompetKu — Aplikasi Dompet E-Wallet Pintar & Mewah (Flutter)

**DompetKu** adalah aplikasi agregator e-wallet personal berbasis Flutter (Android) dengan desain fisik mewah (*Midnight Sapphire & Champagne Gold*), performa 100% offline, dan fitur **Auto-Sync Notifikasi Transaksi di Latar Belakang** (*NotificationListenerService*).

Aplikasi ini menggabungkan seluruh saldo dompet digital (DANA, OVO, GoPay, ShopeePay, dsb.) ke dalam satu tumpukan kartu fisik yang memanjakan mata, menjaga privasi tanpa backend ataupun server pihak ketiga, serta memperbarui mutasi saldo secara otomatis dari notifikasi pembayaran yang masuk ke smartphone.

---

## 🛡️ Prinsip Keamanan & Privasi Mutlak (Zero-Knowledge)

1. **Tanpa Kredensial & Tanpa Login Akun**: DompetKu tidak pernah meminta kredensial akun, email, nomor HP, kata sandi, PIN, ataupun OTP e-wallet.
2. **100% Offline (Local SQLite Drift)**: Seluruh data kartu dan riwayat mutasi tersimpan di perangkat lokal. Tidak ada pengiriman data ke cloud/server mana pun.
3. **Pembayaran Tetap di Aplikasi Resmi**: Transaksi bayar/transfer sesungguhnya tetap dilakukan di aplikasi resmi masing-masing dompet digital via Deep Link / Android Intent.
4. **Proteksi Akses (Biometrik & PIN)**: Dilengkapi otentikasi biometrik (*fingerprint/face*) dan PIN 6-digit dengan proteksi *brute-force lockout*.

---

## ✨ Fitur Unggulan

### 1. Desain Eksklusif & Animasi Halus
- **Midnight Sapphire & Champagne Gold Theme**: Palet warna mewah bernuansa biru safir malam dengan aksen busur cahaya keemasan.
- **Physical Leather Wallet View**: Tumpukan kartu ATM interaktif dengan tekstur dompet fisik, chip logam realistis, dan bayangan dinamis.
- **Ultra-Smooth Spring Animation**: Pergantian fokus kartu memanfaatkan kurva *cubic-bezier* pegas (`Cubic(0.22, 1.0, 0.36, 1.0)`).
- **Exclusive Splash Screen & 3D App Icon**: Animasi pembuka elegan dan ikon aplikasi 3D berkualitas tinggi.

### 2. Auto-Sync Notifikasi Latar Belakang (Android Native)
- **Android `NotificationListenerService`**: Mendeteksi notifikasi resmi dari GoPay, DANA, OVO, dan ShopeePay secara *real-time*.
- **Background Persistent Queue (SharedPreferences)**: Notifikasi yang masuk saat aplikasi tertutup atau dimatikan sistem tetap tersimpan di antrean persisten lokal beserta **timestamp asli saat notifikasi diterima**.
- **Regex Parsing Cerdas**: Mendeteksi nominal, tipe transaksi (Top Up / Pengeluaran / Transfer), dan nama e-wallet secara akurat.
- **Resolusi Notifikasi Ambigu**: Jika notifikasi tidak menyebutkan nama e-wallet secara spesifik, dialog verifikasi pengguna akan muncul agar saldo tidak salah terupdate.

### 3. Manajemen Kartu & Saldo
- **Template Bawaan**: DANA, OVO, GoPay, ShopeePay, serta opsi kartu kustom (bebas memilih warna palet dan nama penyedia).
- **Audit Mutasi Terintegrasi**: Setiap perubahan saldo (manual, koreksi langsung, atau auto-sync) wajib memiliki catatan riwayat mutasi di SQLite.
- **Mode Privasi Sekali Ketuk**: Masking nominal saldo menjadi `••••••••` untuk kenyamanan saat membuka aplikasi di tempat umum.
- **Pencarian & Filter Transaksi**: Filter mutasi berdasarkan rentang tanggal, jenis transaksi, dan kata kunci keterangan.

---

## 🛠️ Tech Stack & Arsitektur

- **Framework**: [Flutter](https://flutter.dev) (Dart 3.7+ / Flutter 3.29+)
- **State Management**: [Riverpod](https://riverpod.dev) (`flutter_riverpod`)
- **Database Lokal**: [Drift (Moor)](https://drift.simonbinder.eu) dengan SQLite engine & code generator
- **Native Android Bridge**:
  - `MethodChannel` (`com.dompetku/notifications`)
  - Kotlin `NotificationService` (`NotificationListenerService`)
- **Otentikasi**: `local_auth` (Biometrik & PIN)
- **App Launcher**: `url_launcher` & `android_intent_plus` (Deep linking ke DANA, OVO, GoPay, ShopeePay)

---

## 🚀 Memulai (Getting Started)

### Prasyarat
- Flutter SDK (v3.29.0 ke atas)
- Android SDK (API Level 26 / Android 8.0 Oreo ke atas)
- Android Studio / VS Code

### Instalasi & Menjalankan

1. **Clone repositori**:
   ```bash
   git clone https://github.com/zulfa45/dompetku.git
   cd dompetku
   ```

2. **Pasang dependensi**:
   ```bash
   flutter pub get
   ```

3. **Generate kode Drift Database** (jika diperlukan):
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

4. **Jalankan Unit & Widget Test**:
   ```bash
   flutter test
   ```

5. **Jalankan Aplikasi di Emulator / Perangkat Android**:
   ```bash
   flutter run
   ```

---

## 🔔 Mengaktifkan Izin Notifikasi di Android

Agar fitur auto-sync notifikasi dapat bekerja:
1. Masuk ke menu **Pengaturan** di dalam aplikasi DompetKu.
2. Ketuk tombol **"Buka Pengaturan Akses Notifikasi"**.
3. Berikan izin **Akses Notifikasi** untuk aplikasi DompetKu.
4. Anda juga dapat melakukan uji coba menggunakan tombol **"Simulasi Notifikasi Masuk"** di menu Pengaturan.

---

## 📄 Lisensi

Proyek ini dibuat untuk keperluan penggunaan pribadi (*personal use*).
