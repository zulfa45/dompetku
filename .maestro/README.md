# Maestro E2E Tests — DompetKu

Folder ini berisi skenario pengujian UI *End-to-End* (E2E) menggunakan **Maestro** untuk aplikasi Flutter Android **DompetKu** (`com.ti23a2.dompetku`).

## Prasyarat Menjalankan

1. **Maestro CLI** sudah terpasang (`maestro --version`).
2. **Emulator Android** berjalan atau **HP Android** terhubung dengan *USB Debugging* aktif (`adb devices`).
3. Aplikasi **DompetKu** sudah terpasang di perangkat/emulator (`flutter install` atau `flutter run`).

## Daftar Flow

| Berkas | Deskripsi Pengujian |
|---|---|
| `subflows/launch_to_home.yaml` | Subflow pembuka: reset state, melewati Splash Screen hingga `PocketCardHolder` (`Saldo Total`) muncul |
| `flows/01_smoke_navigation.yaml` | Verifikasi `PocketCardHolder`, modal `E-Wallet & Dompet Terhubung`, dan navigasi 4 tab (`Dompet`, `Analitik`, `AI Agent`, `Setelan`) |
| `flows/02_wallet_transaction_and_history.yaml` | Pilih kartu DANA, catat Top Up & Pengeluaran, cek saldo akhir, serta cek `Riwayat & Audit Mutasi` |
| `flows/03_privacy_and_custom_wallet.yaml` | Uji toggle Mode Privasi (`••••••••`) di tab Analitik dan tambah kartu kustom (`Bank Jago`) |
| `flows/04_finance_and_ai_agent.yaml` | Buat target tabungan di tab Analitik serta uji rencana bulanan, catat transaksi, dan tanya jawab offline di `AI Agent` |
| `flows/05_notification_simulation.yaml` | Uji fitur Simulasi Notifikasi Top Up di Pengaturan dan cek pembaruan saldo otomatis |
| `flows/06_app_lock_pin.yaml` | Aktifkan kunci PIN (`123456`), restart aplikasi, dan verifikasi buka kunci lewat keypad |
| `flows/07_wallet_transfer.yaml` | Uji tambah pemasukan via tombol cepat `Masuk` dan fitur `Transfer Antar Dompet` |
| `flows/08_negative_zero_transfer.yaml` | Verifikasi transfer nominal Rp0 ditolak dengan pesan validasi |
| `flows/09_negative_pin_validation.yaml` | Uji penolakan PIN baru terlalu pendek dan PIN buka kunci yang salah |
| `flows/10_negative_pin_confirmation_mismatch.yaml` | Verifikasi PIN ditolak jika konfirmasinya berbeda |
| `flows/11_negative_empty_custom_wallet.yaml` | Verifikasi kartu kustom tanpa nama ditolak |
| `flows/12_negative_zero_transaction.yaml` | Verifikasi transaksi dengan nominal Rp0 ditolak |
| `flows/13_negative_same_wallet_transfer.yaml` | Verifikasi transfer ke dompet asal sendiri ditolak |

## Cara Menjalankan

Jalankan seluruh rangkaian test:
```powershell
maestro test .maestro/
```

Atau jalankan satu skenario tertentu:
```powershell
maestro test .maestro/flows/01_smoke_navigation.yaml
```
