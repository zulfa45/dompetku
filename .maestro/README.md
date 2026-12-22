# Maestro E2E Tests — DompetKu

Folder ini berisi skenario pengujian UI *End-to-End* (E2E) menggunakan **Maestro** untuk aplikasi Flutter Android **DompetKu** (`com.dompetku.dompetku`).

## Prasyarat Menjalankan

1. **Maestro CLI** sudah terpasang (`maestro --version`).
2. **Emulator Android** berjalan atau **HP Android** terhubung dengan *USB Debugging* aktif (`adb devices`).
3. Aplikasi **DompetKu** sudah terpasang di perangkat/emulator (`flutter install` atau `flutter run`).

## Daftar Flow

| Berkas | Deskripsi Pengujian |
|---|---|
| `subflows/launch_to_home.yaml` | Subflow pembuka: reset state, melewati Splash Screen hingga layar `TOTAL VAULT BALANCE` muncul |
| `flows/01_smoke_navigation.yaml` | Verifikasi kartu bawaan dan perpindahan antar 3 tab (`Dompet`, `Keuangan`, `AI Agent`) |
| `flows/02_wallet_transaction_and_history.yaml` | Pilih kartu DANA, catat Top Up & Pengeluaran, cek saldo akhir, serta cek Riwayat Gabungan |
| `flows/03_privacy_and_custom_wallet.yaml` | Uji toggle Mode Privasi (`••••••••`) dan tambah kartu kustom (`Bank Jago`) |
| `flows/04_finance_and_ai_agent.yaml` | Buat target tabungan di tab Keuangan serta uji catat transaksi & tanya jawab offline di AI Agent |
| `flows/05_notification_simulation.yaml` | Uji fitur Simulasi Notifikasi Top Up di Pengaturan dan cek pembaruan saldo otomatis |
| `flows/06_app_lock_pin.yaml` | Aktifkan kunci PIN (`123456`), restart aplikasi, dan verifikasi buka kunci lewat keypad |

## Cara Menjalankan

Jalankan seluruh rangkaian test:
```powershell
maestro test .maestro/
```

Atau jalankan satu skenario tertentu:
```powershell
maestro test .maestro/flows/01_smoke_navigation.yaml
```
