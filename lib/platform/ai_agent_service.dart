import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../core/constants.dart';
import '../core/currency_formatter.dart';
import '../data/db/app_database.dart';
import '../data/repositories/settings_repository.dart';
import 'ai_http_client.dart';
import 'notification_parser.dart';
import 'notifications.dart';

/// Ringkasan kondisi keuangan lokal untuk dianalisis oleh AI Agent
class FinancialSnapshot {
  final int totalWalletBalance;
  final int monthlyIncome;
  final int monthlyExpense;
  final int totalSaved;
  final int totalSavingsTarget;
  final Map<String, int> expenseByCategory;
  final List<Wallet> wallets;
  final List<SavingsGoal> savingsGoals;
  final List<MonthlyPlan> monthlyPlans;

  const FinancialSnapshot({
    required this.totalWalletBalance,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.totalSaved,
    required this.totalSavingsTarget,
    required this.expenseByCategory,
    required this.wallets,
    required this.savingsGoals,
    this.monthlyPlans = const [],
  });

  int get netCashflow => monthlyIncome - monthlyExpense;

  double get savingsRate =>
      monthlyIncome > 0 ? ((monthlyIncome - monthlyExpense) / monthlyIncome) * 100 : 0;
}

/// Hasil jawaban AI Agent beserta sumbernya (Gemini Cloud vs Offline Engine)
class AiAdvisorReply {
  final String text;
  final bool usedCloudAi;
  final String? errorMessage;

  const AiAdvisorReply({
    required this.text,
    required this.usedCloudAi,
    this.errorMessage,
  });
}

/// Hasil parsing perintah catat transaksi dari chat (100% offline, tanpa API Key)
class ParsedChatTransaction {
  final String type; // TransactionType.expense atau TransactionType.topUp
  final int amount;
  final Wallet wallet;
  final String category;
  final String note;

  const ParsedChatTransaction({
    required this.type,
    required this.amount,
    required this.wallet,
    required this.category,
    required this.note,
  });
}

/// Hasil parsing perintah transfer antar dompet dari chat (100% offline)
class ParsedChatTransfer {
  final int amount;
  final Wallet fromWallet;
  final Wallet toWallet;
  final String note;

  const ParsedChatTransfer({
    required this.amount,
    required this.fromWallet,
    required this.toWallet,
    required this.note,
  });
}

/// Item rencana bulanan yang dihasilkan oleh AI Agent untuk langsung disimpan ke Manajemen Keuangan
class ParsedChatPlanItem {
  final String allocationType; // spend, savings_invest, obligation
  final String title;
  final int plannedAmount;

  const ParsedChatPlanItem({
    required this.allocationType,
    required this.title,
    required this.plannedAmount,
  });
}

/// AI Agent Hybrid: menggunakan Gemini API (jika API Key tersedia & online)
/// dengan fallback otomatis ke mesin analisis rule-based 100% offline.
class AiAgentService {
  final SettingsRepository _settingsRepo;

  AiAgentService(this._settingsRepo);

  Future<bool> hasApiKey() async {
    final key = await _settingsRepo.getGeminiApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  /// Mem-parsing perintah transfer antar dompet dari chat (misal: "transfer 100rb dari DANA ke Uang Cash")
  ParsedChatTransfer? parseOfflineChatTransfer(
    String message,
    List<Wallet> wallets,
  ) {
    if (wallets.length < 2) return null;
    final lower = message.toLowerCase().trim();
    if (!lower.contains('transfer') && !lower.contains('pindah') && !lower.contains('tarik tunai')) {
      return null;
    }

    final amount = _extractChatAmount(lower);
    if (amount <= 0) return null;

    // Cari posisi kemunculan setiap dompet di pesan; urutan pertama = asal, kedua = tujuan
    final found = <({int index, Wallet wallet})>[];
    for (final w in wallets) {
      final wLower = w.name.toLowerCase();
      int idx = lower.indexOf(wLower);
      if (idx == -1 && wLower == 'uang cash') {
        idx = lower.indexOf('cash');
        if (idx == -1) idx = lower.indexOf('tunai');
      }
      if (idx == -1 && wLower == 'shopeepay') {
        idx = lower.indexOf('shopee');
      }
      if (idx != -1) {
        found.add((index: idx, wallet: w));
      }
    }

    if (found.length < 2) return null;
    found.sort((a, b) => a.index.compareTo(b.index));
    if (found[0].wallet.id == found[1].wallet.id) return null;

    return ParsedChatTransfer(
      amount: amount,
      fromWallet: found[0].wallet,
      toWallet: found[1].wallet,
      note: message.trim(),
    );
  }

  /// Mem-parsing perintah pembuatan rencana bulanan dari chat (100% offline)
  /// Mendukung input nominal per pos maupun pembagian otomatis 50/30/20 dari total gaji/dana
  List<ParsedChatPlanItem>? parseOfflineMonthlyPlans(
    String message, {
    int fallbackBudget = 0,
  }) {
    final lower = message.toLowerCase().trim();
    const triggers = [
      'rencana bulanan',
      'atur rencana',
      'buatkan rencana',
      'buat rencana',
      'bagi uang',
      'alokasi bulanan',
      'alokasikan',
      'budget bulanan',
      '50/30/20',
    ];
    if (!triggers.any((t) => lower.contains(t))) return null;

    // Cek apakah pengguna menyebut nominal spesifik per kategori (spend / tabung / tanggungan)
    final spendSpecific = _extractAmountNearKeyword(
      lower,
      ['spend', 'dipakai', 'pakai', 'jajan', 'harian', 'kebutuhan'],
    );
    final saveSpecific = _extractAmountNearKeyword(
      lower,
      ['tabung', 'tabungan', 'invest', 'investasi'],
    );
    final obligationSpecific = _extractAmountNearKeyword(
      lower,
      ['tanggungan', 'cicilan', 'tagihan', 'kewajiban', 'kos', 'listrik'],
    );

    final customItems = <ParsedChatPlanItem>[];
    if (spendSpecific > 0) {
      customItems.add(ParsedChatPlanItem(
        allocationType: MonthlyPlanType.spend,
        title: 'Uang Bisa Dipakai (Spend)',
        plannedAmount: spendSpecific,
      ));
    }
    if (saveSpecific > 0) {
      customItems.add(ParsedChatPlanItem(
        allocationType: MonthlyPlanType.savingsInvest,
        title: 'Tabungan & Investasi',
        plannedAmount: saveSpecific,
      ));
    }
    if (obligationSpecific > 0) {
      customItems.add(ParsedChatPlanItem(
        allocationType: MonthlyPlanType.obligation,
        title: 'Tanggungan & Kewajiban',
        plannedAmount: obligationSpecific,
      ));
    }

    if (customItems.length >= 2) {
      return customItems;
    }

    // Jika tidak menyebut per pos, gunakan total dana dari pesan atau fallback pemasukan/saldo
    int total = _extractChatAmount(lower);
    if (total <= 0) total = fallbackBudget;
    if (total <= 0) return null;

    final spend = (total * 0.5).round();
    final obligation = (total * 0.3).round();
    final save = total - spend - obligation;

    return [
      ParsedChatPlanItem(
        allocationType: MonthlyPlanType.spend,
        title: 'Uang Bisa Dipakai (50%)',
        plannedAmount: spend,
      ),
      ParsedChatPlanItem(
        allocationType: MonthlyPlanType.obligation,
        title: 'Tanggungan & Tagihan (30%)',
        plannedAmount: obligation,
      ),
      ParsedChatPlanItem(
        allocationType: MonthlyPlanType.savingsInvest,
        title: 'Tabungan & Investasi (20%)',
        plannedAmount: save,
      ),
    ];
  }

  int _extractAmountNearKeyword(String lower, List<String> keywords) {
    for (final kw in keywords) {
      final regex = RegExp(
        '$kw[^0-9]{0,16}(\\d+(?:[\\.,]\\d+)?\\s*(?:jt|juta|rb|ribu|k)|(?:rp\\.?\\s*)?(?:\\d{1,3}(?:\\.\\d{3})+|\\d{3,}))',
      );
      final match = regex.firstMatch(lower);
      if (match != null && match.groupCount >= 1) {
        final parsed = _extractChatAmount(match.group(1)!);
        if (parsed > 0) return parsed;
      }
    }
    return 0;
  }

  /// Mem-parsing pesan chat menjadi transaksi masuk/keluar secara 100% offline (tanpa API Key)
  ParsedChatTransaction? parseOfflineChatTransaction(
    String message,
    List<Wallet> wallets,
  ) {
    if (wallets.isEmpty) return null;
    final lower = message.toLowerCase().trim();

    // Hindari salah deteksi jika pengguna sedang bertanya
    if (lower.endsWith('?') ||
        lower.startsWith('berapa') ||
        lower.startsWith('bagaimana') ||
        lower.startsWith('apa ') ||
        lower.startsWith('analisis')) {
      return null;
    }

    const expenseTriggers = [
      'pengeluaran', 'keluar', 'beli', 'bayar', 'jajan', 'makan',
      'minum', 'ongkir', 'bensin', 'parkir', 'belanja', 'habis',
      'kopi', 'nasi', 'grab', 'gojek', 'catat',
    ];
    const incomeTriggers = [
      'pemasukan', 'masuk', 'top up', 'topup', 'gaji', 'terima', 'dapat',
    ];

    final hasIncome = incomeTriggers.any((k) => lower.contains(k));
    final hasExpense = expenseTriggers.any((k) => lower.contains(k));
    if (!hasIncome && !hasExpense) return null;

    final amount = _extractChatAmount(lower);
    if (amount <= 0) return null;

    final type = hasIncome && !lower.contains('pengeluaran') && !lower.contains('beli') && !lower.contains('bayar')
        ? TransactionType.topUp
        : TransactionType.expense;

    // Cocokkan dompet dari pesan, default ke Uang Cash jika ada, lalu dompet pertama
    Wallet? matchedWallet;
    for (final w in wallets) {
      final wLower = w.name.toLowerCase();
      if (lower.contains(wLower)) {
        matchedWallet = w;
        break;
      }
      if (wLower == 'uang cash' && (lower.contains('cash') || lower.contains('tunai'))) {
        matchedWallet = w;
        break;
      }
      if (wLower == 'shopeepay' && lower.contains('shopee')) {
        matchedWallet = w;
        break;
      }
    }
    matchedWallet ??= wallets.where((w) => w.name.toLowerCase() == 'uang cash').firstOrNull ?? wallets.first;

    final category = _detectChatCategory(lower, type);

    return ParsedChatTransaction(
      type: type,
      amount: amount,
      wallet: matchedWallet,
      category: category,
      note: message.trim(),
    );
  }

  int _extractChatAmount(String lower) {
    // Pola 1: 1.5jt / 1,5 juta / 2jt
    final jtMatch = RegExp(r'(\d+(?:[\.,]\d+)?)\s*(?:jt|juta)\b').firstMatch(lower);
    if (jtMatch != null) {
      final numStr = jtMatch.group(1)!.replaceAll(',', '.');
      final val = double.tryParse(numStr);
      if (val != null && val > 0) return (val * 1000000).round();
    }

    // Pola 2: 25rb / 25 ribu / 25k
    final rbMatch = RegExp(r'(\d+(?:[\.,]\d+)?)\s*(?:rb|ribu|k)\b').firstMatch(lower);
    if (rbMatch != null) {
      final numStr = rbMatch.group(1)!.replaceAll(',', '.');
      final val = double.tryParse(numStr);
      if (val != null && val > 0) return (val * 1000).round();
    }

    // Pola 3: Rp 25.000 atau angka >= 100 (misal 25000 / 25.000)
    final numMatch = RegExp(r'(?:rp\.?\s*)?(\d{1,3}(?:\.\d{3})+|\d{3,})').firstMatch(lower);
    if (numMatch != null) {
      return CurrencyFormatter.parse(numMatch.group(1)!);
    }

    return 0;
  }

  String _detectChatCategory(String lower, String type) {
    if (type == TransactionType.topUp) {
      if (lower.contains('gaji') || lower.contains('bonus')) return TransactionCategory.salary;
      if (lower.contains('transfer')) return TransactionCategory.transfer;
      return TransactionCategory.other;
    }

    if (lower.contains('makan') || lower.contains('minum') || lower.contains('kopi') ||
        lower.contains('nasi') || lower.contains('jajan')) {
      return TransactionCategory.food;
    }
    if (lower.contains('bensin') || lower.contains('parkir') || lower.contains('grab') ||
        lower.contains('gojek') || lower.contains('ojek') || lower.contains('tol')) {
      return TransactionCategory.transport;
    }
    if (lower.contains('listrik') || lower.contains('pulsa') || lower.contains('paket') ||
        lower.contains('wifi') || lower.contains('tagihan')) {
      return TransactionCategory.bills;
    }
    if (lower.contains('nonton') || lower.contains('bioskop') || lower.contains('game')) {
      return TransactionCategory.entertainment;
    }
    if (lower.contains('belanja') || lower.contains('beli')) {
      return TransactionCategory.shopping;
    }
    return TransactionCategory.other;
  }

  /// Validasi cerdas notifikasi transaksi (khususnya kasus ambigu atau butuh verifikasi promo vs transaksi nyata)
  Future<ParsedTransaction> validateNotification({
    required TransactionNotification notification,
    required List<Wallet> availableWallets,
    required ParsedTransaction localParsed,
  }) async {
    if (!_settingsRepo.isAiNotifValidationEnabled()) {
      return localParsed;
    }

    final apiKey = await _settingsRepo.getGeminiApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      return localParsed;
    }

    try {
      final walletNames = availableWallets.map((w) => w.name).join(', ');
      final prompt = '''
Anda adalah validator notifikasi transaksi keuangan Indonesia untuk aplikasi DompetKu.
Tugas: Tentukan apakah notifikasi berikut adalah TRANSAKSI SALDO NYATA yang sudah selesai (uang masuk atau uang keluar), atau BUKAN transaksi (promo, cashback, voucher, ajakan isi saldo, OTP, tagihan belum dibayar, info saldo biasa, gagal).

Package Android: ${notification.packageName}
Judul: ${notification.title}
Isi: ${notification.text}
Daftar dompet pengguna: [$walletNames]

Balas HANYA dengan JSON valid tanpa penjelasan tambahan:
{
  "is_transaction": true/false,
  "type": "top_up" atau "expense" atau "ignored",
  "amount": angka integer (0 jika bukan transaksi),
  "wallet_name": "nama dompet yang paling cocok dari daftar atau null",
  "note": "catatan singkat maks 40 karakter"
}
''';

      final callResult = await _callGemini(apiKey.trim(), prompt);
      if (callResult.text == null) return localParsed;

      final jsonStr = _extractJsonObject(callResult.text!);
      if (jsonStr == null) return localParsed;

      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final isTx = decoded['is_transaction'] == true;
      final typeStr = decoded['type']?.toString() ?? 'ignored';

      if (!isTx || typeStr == 'ignored') {
        return ParsedTransaction(
          status: NotificationParseStatus.ignored,
          rawTitle: notification.title,
          rawText: notification.text,
          timestamp: notification.timestamp,
        );
      }

      final aiAmount = (decoded['amount'] is num)
          ? (decoded['amount'] as num).toInt()
          : localParsed.amount;
      if (aiAmount <= 0) return localParsed;

      final txType = typeStr == TransactionType.topUp
          ? TransactionType.topUp
          : TransactionType.expense;

      final aiWalletName = decoded['wallet_name']?.toString().toLowerCase();
      Wallet? matchedWallet;
      if (aiWalletName != null && aiWalletName != 'null' && aiWalletName.isNotEmpty) {
        for (final w in availableWallets) {
          if (w.name.toLowerCase() == aiWalletName ||
              aiWalletName.contains(w.name.toLowerCase())) {
            matchedWallet = w;
            break;
          }
        }
      }
      matchedWallet ??= availableWallets
          .where((w) => w.id == localParsed.walletId)
          .firstOrNull;

      final cleanNote = decoded['note']?.toString().trim();

      return ParsedTransaction(
        status: matchedWallet != null
            ? NotificationParseStatus.parsed
            : NotificationParseStatus.ambiguous,
        walletId: matchedWallet?.id,
        walletName: matchedWallet?.name,
        type: txType,
        amount: aiAmount,
        note: (cleanNote != null && cleanNote.isNotEmpty)
            ? cleanNote
            : localParsed.note,
        rawTitle: notification.title,
        rawText: notification.text,
        timestamp: notification.timestamp,
      );
    } catch (e) {
      debugPrint('AI validation fallback ke parser lokal: $e');
      return localParsed;
    }
  }

  /// Menguji koneksi API Key Gemini / Vertex AI Express
  Future<String?> testApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) return 'API Key kosong.';
    final res = await _callGemini(trimmed, 'Balas hanya dengan kata: OK');
    if (res.text != null && res.text!.isNotEmpty) {
      return null; // null berarti sukses
    }
    return res.error ?? 'Gagal terhubung ke API.';
  }

  /// Menjawab pertanyaan manajemen uang & memberikan saran berbasis data keuangan pengguna
  Future<AiAdvisorReply> askAdvisor({
    required String question,
    required FinancialSnapshot snapshot,
    List<({bool isUser, String text})> history = const [],
  }) async {
    final apiKey = await _settingsRepo.getGeminiApiKey();
    String? cloudError;
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      try {
        final summary = _buildSnapshotContext(snapshot);
        final recentHistory = history.length > 6
            ? history.sublist(history.length - 6)
            : history;
        final historyText = recentHistory
            .map((m) => '${m.isUser ? "Pengguna" : "AI"}: ${m.text}')
            .join('\n');
        final walletNames = snapshot.wallets.map((w) => w.name).join(', ');

        final prompt = '''
Anda adalah Asisten Keuangan Pribadi (AI Agent) di aplikasi DompetKu.
Berikan jawaban dalam bahasa Indonesia yang ramah, ringkas, praktis, dan berbasis angka nyata pengguna di bawah ini. Jangan pernah meminta PIN, password, atau data sensitif.

Jika pengguna SECARA EKSPLISIT meminta mencatat transaksi baru (pemasukan/pengeluaran), tambahkan tepat 1 baris di paling akhir jawaban dengan format persis:
[[RECORD:type|amount|wallet_name|category|note]]
- type: "expense" atau "top_up"
- amount: angka bulat (contoh: 25000)
- wallet_name: pilih dari [$walletNames]
- category: pilih dari [Makanan & Minuman, Transportasi, Belanja, Tagihan & Utilitas, Hiburan, Transfer, Gaji & Pemasukan, Tabungan, Lainnya]
- note: catatan singkat

Jika pengguna SECARA EKSPLISIT meminta transfer / memindahkan saldo antar dompet, tambahkan tepat 1 baris di paling akhir:
[[TRANSFER:amount|from_wallet|to_wallet|note]]

Jika pengguna meminta membuatkan atau mengatur RENCANA BULANAN (pembagian uang untuk spend/dipakai, tabungan/investasi, dan tanggungan), langsung buatkan di aplikasi dengan menambahkan baris berikut di paling akhir jawaban (boleh 1-3 baris):
[[PLAN:allocation_type|title|planned_amount]]
- allocation_type: "spend" (uang bisa dipakai), "savings_invest" (tabungan/investasi), atau "obligation" (tanggungan/kewajiban)
- title: nama pos singkat (misal: Uang Bisa Dipakai, Tabungan & Investasi, Tanggungan Bulanan)
- planned_amount: angka bulat dalam Rupiah (contoh: 1500000)

Jika pengguna hanya bertanya, berdiskusi biasa, atau meminta analisis tanpa membuat rencana/transaksi baru, JANGAN sertakan [[RECORD:...]], [[TRANSFER:...]], atau [[PLAN:...]].

Data Keuangan Pengguna Saat Ini:
$summary

Riwayat Chat Terakhir:
$historyText

Pesan Pengguna Terbaru:
"$question"
''';
        final callResult = await _callGemini(apiKey.trim(), prompt);
        if (callResult.text != null && callResult.text!.trim().isNotEmpty) {
          return AiAdvisorReply(text: callResult.text!.trim(), usedCloudAi: true);
        }
        cloudError = callResult.error;
      } catch (e) {
        cloudError = e.toString();
        debugPrint('AI Advisor fallback ke mode offline: $e');
      }
    }

    return AiAdvisorReply(
      text: _generateOfflineAdvice(question, snapshot),
      usedCloudAi: false,
      errorMessage: cloudError,
    );
  }

  String _buildSnapshotContext(FinancialSnapshot s) {
    final walletList = s.wallets
        .map((w) => '- ${w.name}: ${CurrencyFormatter.format(w.balance)}')
        .join('\n');
    final catList = s.expenseByCategory.entries
        .map((e) => '- ${e.key}: ${CurrencyFormatter.format(e.value)}')
        .join('\n');
    final goalsList = s.savingsGoals
        .map((g) =>
            '- ${g.name}: ${CurrencyFormatter.format(g.currentAmount)} / ${CurrencyFormatter.format(g.targetAmount)}')
        .join('\n');
    final plansList = s.monthlyPlans
        .map((p) =>
            '- ${p.title} (${MonthlyPlanType.getLabel(p.allocationType)}): Realisasi ${CurrencyFormatter.format(p.realizedAmount)} / Rencana ${CurrencyFormatter.format(p.plannedAmount)}')
        .join('\n');

    return '''
Total Saldo Seluruh Dompet (termasuk Uang Cash): ${CurrencyFormatter.format(s.totalWalletBalance)}
Pemasukan Bulan Ini: ${CurrencyFormatter.format(s.monthlyIncome)}
Pengeluaran Bulan Ini: ${CurrencyFormatter.format(s.monthlyExpense)}
Arus Kas Bersih Bulan Ini: ${CurrencyFormatter.format(s.netCashflow, showSign: true)}
Total Tabungan Terkumpul: ${CurrencyFormatter.format(s.totalSaved)} dari target ${CurrencyFormatter.format(s.totalSavingsTarget)}

Rincian Dompet:
${walletList.isEmpty ? '- Belum ada dompet' : walletList}

Pengeluaran per Kategori Bulan Ini:
${catList.isEmpty ? '- Belum ada pengeluaran tercatat' : catList}

Target Tabungan:
${goalsList.isEmpty ? '- Belum ada target tabungan' : goalsList}

Rencana Alokasi Bulanan:
${plansList.isEmpty ? '- Belum ada rencana bulanan' : plansList}
''';
  }

  /// Mesin analisis keuangan 100% offline (fallback cerdas)
  String _generateOfflineAdvice(String question, FinancialSnapshot s) {
    final q = question.toLowerCase();
    final topCat = s.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (q.contains('tabung') || q.contains('target') || q.contains('saving')) {
      if (s.savingsGoals.isEmpty) {
        final suggested = s.monthlyIncome > 0 ? (s.monthlyIncome * 0.2).round() : 500000;
        return 'Anda belum memiliki target tabungan.\n\n'
            'Saran: Buat kantong tabungan di tab **Keuangan** (misal Dana Darurat) dan sisihkan minimal **${CurrencyFormatter.format(suggested)}** (20% dari pemasukan atau target awal) secara rutin.';
      }
      final remaining = (s.totalSavingsTarget - s.totalSaved).clamp(0, 1 << 60);
      final pct = s.totalSavingsTarget > 0
          ? ((s.totalSaved / s.totalSavingsTarget) * 100).toStringAsFixed(1)
          : '0';
      return 'Progres tabungan Anda saat ini mencapai **$pct%** (${CurrencyFormatter.format(s.totalSaved)} dari ${CurrencyFormatter.format(s.totalSavingsTarget)}).\n\n'
          'Sisa yang perlu dikumpulkan: **${CurrencyFormatter.format(remaining)}**. '
          '${s.netCashflow > 0 ? 'Arus kas bulan ini masih surplus ${CurrencyFormatter.format(s.netCashflow)}, Anda bisa mengalokasikan sebagian ke tabungan!' : 'Fokus kurangi pengeluaran kategori terbesar terlebih dahulu agar bisa rutin setor tabungan.'}';
    }

    if (q.contains('boros') || q.contains('hemat') || q.contains('kategori') || q.contains('pengeluaran')) {
      if (topCat.isEmpty) {
        return 'Belum ada pengeluaran yang tercatat bulan ini. Catat pengeluaran Anda di halaman detail dompet atau tab **Keuangan** agar saya bisa menganalisis pola belanja Anda.';
      }
      final biggest = topCat.first;
      final pct = s.monthlyExpense > 0
          ? ((biggest.value / s.monthlyExpense) * 100).toStringAsFixed(1)
          : '0';
      return 'Kategori pengeluaran terbesar Anda bulan ini adalah **${biggest.key}** sebesar **${CurrencyFormatter.format(biggest.value)}** ($pct% dari total pengeluaran ${CurrencyFormatter.format(s.monthlyExpense)}).\n\n'
          'Tips hemat: Tetapkan batas mingguan untuk kategori ${biggest.key} dan pangkas 10–15% (~${CurrencyFormatter.format((biggest.value * 0.15).round())}) untuk langsung dialihkan ke Tabungan.';
    }

    // Ringkasan menyeluruh default
    final buffer = StringBuffer();
    buffer.writeln('📊 **Ringkasan Analisis Keuangan (Mode Offline)**\n');
    buffer.writeln('• Total Saldo Aktif: **${CurrencyFormatter.format(s.totalWalletBalance)}**');
    buffer.writeln('• Pemasukan Bulan Ini: **${CurrencyFormatter.format(s.monthlyIncome)}**');
    buffer.writeln('• Pengeluaran Bulan Ini: **${CurrencyFormatter.format(s.monthlyExpense)}**');
    buffer.writeln(
        '• Arus Kas Bersih: **${CurrencyFormatter.format(s.netCashflow, showSign: true)}**\n');

    if (s.monthlyIncome > 0) {
      final rate = s.savingsRate;
      if (rate >= 20) {
        buffer.writeln(
            '✅ **Kesehatan Kas Baik**: Rasio sisa kas Anda **${rate.toStringAsFixed(1)}%** (sudah memenuhi standar ideal ≥20%). Pertahankan konsistensi setor ke kantong tabungan!');
      } else if (rate > 0) {
        buffer.writeln(
            '⚠️ **Perlu Optimasi**: Sisa kas bulan ini **${rate.toStringAsFixed(1)}%**. Coba tekan pengeluaran non-prioritas agar mendekati rasio tabungan ideal 20%.');
      } else {
        buffer.writeln(
            '🚨 **Defisit Arus Kas**: Pengeluaran bulan ini melebihi pemasukan. Evaluasi pengeluaran terbesar dan tunda belanja sekunder.');
      }
    } else {
      buffer.writeln(
          '💡 Belum ada pemasukan tercatat bulan ini. Catat pemasukan atau aktifkan Auto-Sync notifikasi agar analisis arus kas semakin akurat.');
    }

    if (topCat.isNotEmpty) {
      buffer.writeln(
          '\n📌 Pengeluaran terbesar: **${topCat.first.key}** (${CurrencyFormatter.format(topCat.first.value)}).');
    }

    return buffer.toString();
  }

  Future<({String? text, String? error})> _callGemini(String apiKey, String prompt) async {
    final encodedKey = Uri.encodeQueryComponent(apiKey);
    // Mendukung Google AI Studio (AIza...) dan Vertex AI Express Mode (AQ....)
    final endpoints = apiKey.startsWith('AQ.')
        ? [
            'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-3.5-flash-lite:generateContent?key=$encodedKey',
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=$encodedKey',
          ]
        : [
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=$encodedKey',
            'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-3.5-flash-lite:generateContent?key=$encodedKey',
          ];

    String? lastError;
    for (final endpoint in endpoints) {
      final res = await _postGenerateContent(Uri.parse(endpoint), prompt);
      if (res.text != null) return res;
      lastError = res.error;
    }
    return (text: null, error: lastError);
  }

  Future<({String? text, String? error})> _postGenerateContent(Uri uri, String prompt) async {
    try {
      final payload = jsonEncode({
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': prompt}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.2,
        }
      });

      final response = await postJson(uri.toString(), payload);
      final body = response.body;
      if (response.statusCode != 200) {
        String detail = response.statusCode == 0
            ? 'Koneksi diblokir browser (CORS) atau jaringan offline'
            : 'HTTP ${response.statusCode}';
        try {
          final errJson = jsonDecode(body);
          final msg = errJson['error']?['message']?.toString();
          if (msg != null && msg.isNotEmpty) {
            detail = 'HTTP ${response.statusCode}: $msg';
          }
        } catch (_) {}
        return (text: null, error: detail);
      }

      final data = jsonDecode(body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        return (text: null, error: 'Respons AI kosong.');
      }
      final content = candidates[0]['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) {
        return (text: null, error: 'Teks respons AI kosong.');
      }
      return (text: parts[0]['text']?.toString(), error: null);
    } catch (e) {
      return (text: null, error: e.toString());
    }
  }

  String? _extractJsonObject(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;
    return raw.substring(start, end + 1);
  }
}
