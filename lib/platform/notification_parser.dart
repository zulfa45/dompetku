import '../core/constants.dart';
import '../core/currency_formatter.dart';
import '../data/db/app_database.dart';
import 'notifications.dart';

enum NotificationParseStatus {
  parsed,     // Berhasil dikenali dan siap disinkronkan otomatis
  ambiguous,  // Terdeteksi nominal namun butuh konfirmasi pengguna (F-12)
  ignored,    // Bukan transaksi keuangan (promo/diskon/chat)
}

class ParsedTransaction {
  final NotificationParseStatus status;
  final String? walletId;
  final String? walletName;
  final String type; // top_up atau expense
  final int amount;
  final String? note;
  final String rawTitle;
  final String rawText;
  final DateTime timestamp;

  const ParsedTransaction({
    required this.status,
    this.walletId,
    this.walletName,
    this.type = TransactionType.expense,
    this.amount = 0,
    this.note,
    required this.rawTitle,
    required this.rawText,
    required this.timestamp,
  });
}

class NotificationParser {
  // Kata kunci pengabaian (promo, marketing, tips, voucher)
  static final List<String> _ignoreKeywords = [
    'promo', 'diskon', 'voucher', 'cashback hingga', 'kupon',
    'ajak teman', 'klaim hadiah', 'klaim reward', 'tips', 'suka-suka',
    'bunga', 'rekomendasi', 'peringatan masuk akun', 'kode otp'
  ];

  // Kata kunci uang masuk / Top Up
  static final List<String> _incomeKeywords = [
    'top up', 'topup', 'isi saldo', 'menerima', 'transfer masuk',
    'bertambah', 'masuk ke saldo', 'diterima dari', 'kamu dapat transfer',
    'saldo ditambahkan', 'berhasil diisi', 'diterima sebesar'
  ];

  // Kata kunci uang keluar / Pembayaran
  static final List<String> _expenseKeywords = [
    'pembayaran', 'bayar', 'kirim uang', 'transfer ke', 'keluar',
    'telah membayar', 'berhasil membayar', 'terpotong', 'kamu bayar',
    'transaksi berhasil', 'berhasil kirim', 'pembelian'
  ];

  /// Melakukan parsing notifikasi Android dan mencocokkannya dengan kartu dompet yang ada
  static ParsedTransaction parse(TransactionNotification notification, List<Wallet> availableWallets) {
    final fullText = '${notification.title} ${notification.text}'.toLowerCase();

    // 1. Filter out promo dan pesan non-transaksi
    for (final kw in _ignoreKeywords) {
      if (fullText.contains(kw) && !fullText.contains('berhasil')) {
        return ParsedTransaction(
          status: NotificationParseStatus.ignored,
          rawTitle: notification.title,
          rawText: notification.text,
          timestamp: notification.timestamp,
        );
      }
    }

    // 2. Ekstrak Nominal Rupiah
    final amount = _extractAmount(notification.title, notification.text);
    if (amount <= 0) {
      return ParsedTransaction(
        status: NotificationParseStatus.ignored,
        rawTitle: notification.title,
        rawText: notification.text,
        timestamp: notification.timestamp,
      );
    }

    // 3. Cocokkan Dompet (Wallet)
    Wallet? matchedWallet;
    for (final w in availableWallets) {
      // Cocokkan berdasarkan package name Android
      if (w.androidPackage != null &&
          w.androidPackage!.trim().isNotEmpty &&
          notification.packageName.toLowerCase().contains(w.androidPackage!.trim().toLowerCase())) {
        matchedWallet = w;
        break;
      }
      // Cocokkan berdasarkan nama dompet di dalam teks
      if (fullText.contains(w.name.toLowerCase())) {
        matchedWallet = w;
        break;
      }
    }

    // 4. Tentukan Arah Transaksi (Top Up vs Pengeluaran)
    String? transactionType;
    for (final kw in _incomeKeywords) {
      if (fullText.contains(kw)) {
        transactionType = TransactionType.topUp;
        break;
      }
    }

    if (transactionType == null) {
      for (final kw in _expenseKeywords) {
        if (fullText.contains(kw)) {
          transactionType = TransactionType.expense;
          break;
        }
      }
    }

    // Buat keterangan ringkas
    final cleanNote = _generateCleanNote(notification.title, notification.text, transactionType);

    // 5. Klasifikasikan: Pasti (Parsed) atau Ambigu (Ambiguous)
    if (matchedWallet != null && transactionType != null) {
      return ParsedTransaction(
        status: NotificationParseStatus.parsed,
        walletId: matchedWallet.id,
        walletName: matchedWallet.name,
        type: transactionType,
        amount: amount,
        note: cleanNote,
        rawTitle: notification.title,
        rawText: notification.text,
        timestamp: notification.timestamp,
      );
    } else {
      // Nominal ditemukan namun dompet atau tipe tidak 100% pasti (F-12)
      return ParsedTransaction(
        status: NotificationParseStatus.ambiguous,
        walletId: matchedWallet?.id,
        walletName: matchedWallet?.name,
        type: transactionType ?? TransactionType.expense,
        amount: amount,
        note: cleanNote,
        rawTitle: notification.title,
        rawText: notification.text,
        timestamp: notification.timestamp,
      );
    }
  }

  /// Ekstraksi nominal Rupiah dari teks notifikasi
  static int _extractAmount(String title, String text) {
    final combined = '$title $text';

    // Pola 1: Rp 50.000 atau Rp. 50.000 atau Rp50.000
    final rpRegex = RegExp(r'Rp\.?\s*([0-9\.\,]+)', caseSensitive: false);
    final match = rpRegex.firstMatch(combined);
    if (match != null && match.groupCount >= 1) {
      final rawNum = match.group(1)!;
      final parsed = CurrencyFormatter.parse(rawNum);
      if (parsed > 0) return parsed;
    }

    // Pola 2: Angka diikuti kata "rupiah" misal "50000 rupiah"
    final rupiahWordRegex = RegExp(r'([0-9\.\,]+)\s*(?:rupiah)', caseSensitive: false);
    final match2 = rupiahWordRegex.firstMatch(combined);
    if (match2 != null && match2.groupCount >= 1) {
      final rawNum = match2.group(1)!;
      final parsed = CurrencyFormatter.parse(rawNum);
      if (parsed > 0) return parsed;
    }

    return 0;
  }

  /// Membuat catatan singkat yang rapi dari notifikasi
  static String _generateCleanNote(String title, String text, String? type) {
    if (text.isNotEmpty && text.length < 60) {
      return text.trim();
    }
    if (title.isNotEmpty && !title.toLowerCase().contains('berhasil')) {
      return title.trim();
    }
    return type == TransactionType.topUp ? 'Top Up Otomatis' : 'Pembayaran Otomatis';
  }
}
