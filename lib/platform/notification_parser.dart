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

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ParsedTransaction &&
        other.rawTitle == rawTitle &&
        other.rawText == rawText &&
        other.amount == amount &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(rawTitle, rawText, amount, timestamp);
}

class NotificationParser {
  // Kata kunci pengabaian (promo, marketing, tips, voucher, OTP, ajakan, gagal)
  static final List<String> _ignoreKeywords = [
    'promo', 'diskon', 'voucher', 'cashback', 'kupon',
    'ajak teman', 'klaim hadiah', 'klaim reward', 'klaim voucher',
    'klaim bonus', 'bonus saldo', 'undian', 'menangkan', 'hadiah',
    'gratis', 'hemat ', 'potongan', 'flash sale', 'ekstra', 'spesial',
    'khusus untukmu', 'jangan lewatkan', 'berakhir', 'tips', 'suka-suka',
    'bunga', 'rekomendasi', 'peringatan masuk akun', 'kode otp', 'otp',
    'verifikasi', 'login', 'kata sandi', 'hingga rp', 'sampai dengan',
    'minimal ', 'maksimal ', 'yuk ', 'segera ', 'dapatkan ', 'raih ',
    'nikmati ', 'buruan', 'kesempatan', 'paylater', 'limit', 'cicil',
    'pinjaman', 'tagihan jatuh tempo', 'jatuh tempo', 'menunggu pembayaran',
    'belum dibayar', 'gagal', 'dibatalkan', 'kadaluarsa', 'kedaluwarsa',
  ];

  // Indikator bahwa transaksi benar-benar sudah selesai/terjadi
  static final List<String> _completionIndicators = [
    'berhasil', 'sukses', 'telah', 'selesai', 'disetujui',
    'terkonfirmasi', 'terpotong', 'bertambah',
  ];

  // Kata kunci kuat uang masuk / Top Up (sudah pasti transaksi selesai)
  static final List<String> _strongIncomeKeywords = [
    'bertambah', 'masuk ke saldo', 'diterima dari', 'kamu dapat transfer',
    'saldo ditambahkan', 'berhasil diisi', 'diterima sebesar', 'transfer masuk',
    'berhasil top up', 'top up berhasil', 'top up sukses', 'isi saldo berhasil',
    'berhasil menerima', 'telah diterima',
  ];

  // Kata kunci umum uang masuk (wajib disertai indikator transaksi selesai)
  static final List<String> _genericIncomeKeywords = [
    'top up', 'topup', 'isi saldo', 'menerima',
  ];

  // Kata kunci kuat uang keluar / Pembayaran (sudah pasti transaksi selesai)
  static final List<String> _strongExpenseKeywords = [
    'telah membayar', 'berhasil membayar', 'terpotong', 'kamu bayar',
    'berhasil kirim', 'pembayaran berhasil', 'pembayaran sukses',
    'transaksi berhasil', 'transaksi sukses', 'berhasil bayar',
    'transfer berhasil', 'berhasil transfer',
  ];

  // Kata kunci umum uang keluar (wajib disertai indikator transaksi selesai)
  static final List<String> _genericExpenseKeywords = [
    'pembayaran', 'bayar', 'kirim uang', 'transfer ke', 'keluar', 'pembelian',
  ];

  /// Melakukan parsing notifikasi Android dan mencocokkannya dengan kartu dompet yang ada
  static ParsedTransaction parse(TransactionNotification notification, List<Wallet> availableWallets) {
    final fullText = '${notification.title} ${notification.text}'.toLowerCase();

    // 1. Filter out promo, ajakan, OTP, dan pesan non-transaksi (tanpa pengecualian "berhasil")
    for (final kw in _ignoreKeywords) {
      if (fullText.contains(kw)) {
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

    // 3. Tentukan Arah Transaksi (Top Up vs Pengeluaran)
    final hasCompletion = _completionIndicators.any((ind) => fullText.contains(ind));
    String? transactionType;

    if (_strongIncomeKeywords.any((kw) => fullText.contains(kw)) ||
        (hasCompletion && _genericIncomeKeywords.any((kw) => fullText.contains(kw)))) {
      transactionType = TransactionType.topUp;
    } else if (_strongExpenseKeywords.any((kw) => fullText.contains(kw)) ||
        (hasCompletion && _genericExpenseKeywords.any((kw) => fullText.contains(kw)))) {
      transactionType = TransactionType.expense;
    }

    // Jika bukan transaksi pemasukan maupun pengeluaran yang jelas, abaikan!
    if (transactionType == null) {
      return ParsedTransaction(
        status: NotificationParseStatus.ignored,
        rawTitle: notification.title,
        rawText: notification.text,
        timestamp: notification.timestamp,
      );
    }

    // 4. Cocokkan Dompet (Wallet)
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

    // Buat keterangan ringkas
    final cleanNote = _generateCleanNote(notification.title, notification.text, transactionType);

    // 5. Klasifikasikan: Pasti (Parsed) atau Ambigu (Ambiguous)
    if (matchedWallet != null) {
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
      // Transaksi terdeteksi namun dompet tidak terdaftar / tidak pasti (F-12)
      return ParsedTransaction(
        status: NotificationParseStatus.ambiguous,
        walletId: null,
        walletName: null,
        type: transactionType,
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
