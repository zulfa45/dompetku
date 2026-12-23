import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/core/currency_formatter.dart';
import 'package:dompetku/core/crypto_utils.dart';
import 'package:dompetku/core/constants.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/data/repositories/settings_repository.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:dompetku/data/repositories/transaction_repository.dart';
import 'package:dompetku/platform/ai_agent_service.dart';
import 'package:dompetku/platform/notifications.dart';
import 'package:dompetku/platform/notification_parser.dart';

void main() {
  group('CurrencyFormatter Tests', () {
    test('Format angka positif normal', () {
      expect(CurrencyFormatter.format(150000), 'Rp150.000');
      expect(CurrencyFormatter.format(0), 'Rp0');
      expect(CurrencyFormatter.format(1250000), 'Rp1.250.000');
    });

    test('Format dengan mode sembunyikan (hide = true)', () {
      expect(CurrencyFormatter.format(150000, hide: true), '••••••••');
    });

    test('Format dengan tanda positif / negatif (showSign = true)', () {
      expect(CurrencyFormatter.format(25000, showSign: true), '+Rp25.000');
      expect(CurrencyFormatter.format(-25000, showSign: true), '-Rp25.000');
      expect(CurrencyFormatter.format(0, showSign: true), 'Rp0');
      expect(CurrencyFormatter.format(-50000), '-Rp50.000');
    });

    test('Parse string berformat Rupiah menjadi integer', () {
      expect(CurrencyFormatter.parse('150.000'), 150000);
      expect(CurrencyFormatter.parse('Rp 500.000'), 500000);
      expect(CurrencyFormatter.parse('abc'), 0);
      expect(CurrencyFormatter.parse(''), 0);
    });

    test('Format input dinamis saat mengetik angka', () {
      expect(CurrencyFormatter.formatInput('150000'), '150.000');
      expect(CurrencyFormatter.formatInput('Rp 25.000'), '25.000');
      expect(CurrencyFormatter.formatInput('0'), '');
      expect(CurrencyFormatter.formatInput('abc'), '');
    });
  });

  group('Constants Label Tests', () {
    test('Label TransactionType dan MonthlyPlanType terpetakan dengan benar', () {
      expect(TransactionType.getLabel(TransactionType.topUp), 'Top Up');
      expect(TransactionType.getLabel(TransactionType.expense), 'Pengeluaran');
      expect(TransactionType.getLabel(TransactionType.adjustment), 'Penyesuaian');
      expect(TransactionType.getLabel('custom'), 'custom');

      expect(MonthlyPlanType.getLabel(MonthlyPlanType.spend), 'Uang Bisa Dipakai (Spend)');
      expect(MonthlyPlanType.getLabel(MonthlyPlanType.savingsInvest), 'Tabungan & Investasi');
      expect(MonthlyPlanType.getLabel(MonthlyPlanType.obligation), 'Tanggungan & Kewajiban');
      expect(MonthlyPlanType.getLabel('other_plan'), 'other_plan');
    });
  });

  group('CryptoUtils PIN Hash Tests', () {
    test('Hash PIN konsisten dan validasi berhasil', () {
      const pin = '1234';
      final hash = CryptoUtils.hashPin(pin);
      expect(hash.isNotEmpty, true);
      expect(CryptoUtils.verifyPin('1234', hash), true);
      expect(CryptoUtils.verifyPin('4321', hash), false);
    });

    test('Salt berbeda menghasilkan hash berbeda dan verifikasi dengan salt cocok', () {
      const pin = '654321';
      final hashA = CryptoUtils.hashPin(pin, salt: 'Salt_A');
      final hashB = CryptoUtils.hashPin(pin, salt: 'Salt_B');
      expect(hashA, isNot(equals(hashB)));
      expect(CryptoUtils.verifyPin(pin, hashA, salt: 'Salt_A'), true);
      expect(CryptoUtils.verifyPin(pin, hashA, salt: 'Salt_B'), false);
    });
  });

  group('Database & Repository Audit Trail Tests', () {
    late AppDatabase db;
    late WalletRepository walletRepo;
    late TransactionRepository txRepo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      walletRepo = WalletRepository(db);
      txRepo = TransactionRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('Seed awal menghasilkan 5 dompet bawaan termasuk Uang Cash', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      expect(wallets.length, 5);
      expect(
        wallets.map((w) => w.name).toList(),
        containsAll(['DANA', 'OVO', 'GoPay', 'ShopeePay', 'Uang Cash']),
      );
      expect(wallets.every((w) => w.balance == 0), true);
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');
      expect(cash.androidPackage, isNull);
      expect(cash.deepLink, isNull);
    });

    test('restoreMissingDefaultWallets mengembalikan template yang terhapus tanpa duplikasi', () async {
      await db.seedDefaultWallets();
      var wallets = await walletRepo.getAllWallets();
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');
      await walletRepo.deleteWallet(cash.id);

      wallets = await walletRepo.getAllWallets();
      expect(wallets.length, 4);

      await db.restoreMissingDefaultWallets();
      wallets = await walletRepo.getAllWallets();
      expect(wallets.length, 5);
      expect(wallets.any((w) => w.name == 'Uang Cash'), true);
    });

    test('Aturan Saldo & Transaksi: Top Up dan Expense mengubah saldo dan mencatat transaksi', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');

      // 1. Top Up 100.000
      await txRepo.recordTransaction(
        walletId: dana.id,
        type: TransactionType.topUp,
        amount: 100000,
        note: 'Isi saldo dari rekening',
        timestamp: DateTime(2026, 1, 1, 10, 0),
      );

      var updatedDana = await walletRepo.getWalletById(dana.id);
      expect(updatedDana?.balance, 100000);

      // 2. Pengeluaran 35.000
      await txRepo.recordTransaction(
        walletId: dana.id,
        type: TransactionType.expense,
        amount: 35000,
        note: 'Beli kopi',
        timestamp: DateTime(2026, 1, 1, 11, 0),
      );

      updatedDana = await walletRepo.getWalletById(dana.id);
      expect(updatedDana?.balance, 65000);

      // Verifikasi catatan riwayat tersimpan lengkap
      final txList = await db.watchTransactionsForWallet(dana.id).first;
      expect(txList.length, 2);
      expect(txList[0].amount, 35000);
      expect(txList[1].amount, 100000);
    });

    test('Koreksi Saldo Langsung (adjustment) mencatat selisih dengan tepat', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final ovo = wallets.firstWhere((w) => w.name == 'OVO');

      await txRepo.adjustBalance(
        walletId: ovo.id,
        targetBalance: 75000,
        note: 'Penyesuaian saldo riil',
      );

      final updatedOvo = await walletRepo.getWalletById(ovo.id);
      expect(updatedOvo?.balance, 75000);

      final txList = await db.watchTransactionsForWallet(ovo.id).first;
      expect(txList.length, 1);
      expect(txList.first.type, TransactionType.adjustment);
      expect(txList.first.amount, 75000);
    });

    test('Hapus dompet menghapus kartu dan riwayat transaksinya', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final gopay = wallets.firstWhere((w) => w.name == 'GoPay');

      await txRepo.recordTransaction(
        walletId: gopay.id,
        type: TransactionType.topUp,
        amount: 50000,
      );

      await walletRepo.deleteWallet(gopay.id);

      final deletedWallet = await walletRepo.getWalletById(gopay.id);
      expect(deletedWallet, isNull);

      final remainingTx = await db.watchTransactionsForWallet(gopay.id).first;
      expect(remainingTx.isEmpty, true);
    });

    test('Tabungan (SavingsGoal): setor dan tarik memperbarui saldo dompet dan tabungan secara atomic', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');

      await txRepo.recordTransaction(
        walletId: cash.id,
        type: TransactionType.topUp,
        amount: 200000,
        category: TransactionCategory.salary,
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      await db.insertSavingsGoal(
        SavingsGoalsCompanion.insert(
          id: 'goal-1',
          name: 'Dana Darurat',
          targetAmount: 500000,
          currentAmount: const Value(0),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await db.allocateToSavings(goalId: 'goal-1', walletId: cash.id, amount: 75000);
      var updatedCash = await walletRepo.getWalletById(cash.id);
      var goals = await db.getAllSavingsGoals();
      expect(updatedCash?.balance, 125000);
      expect(goals.first.currentAmount, 75000);

      await db.withdrawFromSavings(goalId: 'goal-1', walletId: cash.id, amount: 25000);
      updatedCash = await walletRepo.getWalletById(cash.id);
      goals = await db.getAllSavingsGoals();
      expect(updatedCash?.balance, 150000);
      expect(goals.first.currentAmount, 50000);
    });

    test('Rencana Bulanan (MonthlyPlan): tambah pos dan catat realisasi dengan potong dompet', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');

      await txRepo.recordTransaction(
        walletId: dana.id,
        type: TransactionType.topUp,
        amount: 2500000,
        category: TransactionCategory.salary,
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      await db.insertMonthlyPlan(
        MonthlyPlansCompanion.insert(
          id: 'plan-1',
          title: 'Cicilan & Tanggungan',
          allocationType: MonthlyPlanType.obligation,
          plannedAmount: 750000,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await db.addMonthlyPlanRealization(
        planId: 'plan-1',
        amount: 250000,
        walletId: dana.id,
      );

      final plans = await db.getAllMonthlyPlans();
      final updatedDana = await walletRepo.getWalletById(dana.id);
      expect(plans.length, 1);
      expect(plans.first.realizedAmount, 250000);
      expect(updatedDana?.balance, 2250000);
    });

    test('Transfer antar dompet memindahkan saldo & menghitung biaya admin secara atomic', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');

      await txRepo.recordTransaction(
        walletId: dana.id,
        type: TransactionType.topUp,
        amount: 500000,
      );

      await txRepo.transferBetweenWallets(
        fromWalletId: dana.id,
        toWalletId: cash.id,
        amount: 200000,
        adminFee: 2500,
      );

      final updatedDana = await walletRepo.getWalletById(dana.id);
      final updatedCash = await walletRepo.getWalletById(cash.id);
      expect(updatedDana?.balance, 297500);
      expect(updatedCash?.balance, 200000);
    });

    test('deleteTransactionAndRevertBalance menghapus mutasi dan mengembalikan saldo dompet', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final ovo = wallets.firstWhere((w) => w.name == 'OVO');

      await txRepo.recordTransaction(
        walletId: ovo.id,
        type: TransactionType.topUp,
        amount: 100000,
      );
      await txRepo.recordTransaction(
        walletId: ovo.id,
        type: TransactionType.expense,
        amount: 40000,
      );

      var txList = await db.watchTransactionsForWallet(ovo.id).first;
      final expenseTx = txList.firstWhere((t) => t.type == TransactionType.expense);

      await txRepo.deleteTransaction(expenseTx.id);

      final updatedOvo = await walletRepo.getWalletById(ovo.id);
      expect(updatedOvo?.balance, 100000);
      txList = await db.watchTransactionsForWallet(ovo.id).first;
      expect(txList.length, 1);

      // Rollback juga transaksi top_up dan adjustment, serta aman untuk id tidak ditemukan
      await txRepo.adjustBalance(walletId: ovo.id, targetBalance: 130000);
      txList = await db.watchTransactionsForWallet(ovo.id).first;
      final adjTx = txList.firstWhere((t) => t.type == TransactionType.adjustment);
      await txRepo.deleteTransaction(adjTx.id);
      expect((await walletRepo.getWalletById(ovo.id))?.balance, 100000);

      final topUpTx = txList.firstWhere((t) => t.type == TransactionType.topUp);
      await txRepo.deleteTransaction(topUpTx.id);
      expect((await walletRepo.getWalletById(ovo.id))?.balance, 0);

      await txRepo.deleteTransaction('non-existent-tx-id');
      expect((await walletRepo.getWalletById(ovo.id))?.balance, 0);
    });

    test('Validasi error pada transfer antar dompet', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');

      await expectLater(
        () => txRepo.transferBetweenWallets(fromWalletId: dana.id, toWalletId: dana.id, amount: 10000),
        throwsException,
      );
      await expectLater(
        () => txRepo.transferBetweenWallets(fromWalletId: dana.id, toWalletId: cash.id, amount: 0),
        throwsException,
      );
      await expectLater(
        () => txRepo.transferBetweenWallets(fromWalletId: dana.id, toWalletId: cash.id, amount: 10000, adminFee: -1),
        throwsException,
      );
      await expectLater(
        () => txRepo.transferBetweenWallets(fromWalletId: dana.id, toWalletId: 'missing', amount: 10000),
        throwsException,
      );
    });

    test('seedDefaultWallets bersifat idempoten dan tidak menggandakan dompet', () async {
      await db.seedDefaultWallets();
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      expect(wallets.length, 5);
    });

    test('Koreksi saldo langsung dengan selisih 0 tidak membuat transaksi baru dan selisih negatif mengurangi saldo', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final ovo = wallets.firstWhere((w) => w.name == 'OVO');

      // Selisih 0 saat saldo masih 0 -> tidak ada transaksi
      await txRepo.adjustBalance(walletId: ovo.id, targetBalance: 0);
      var txList = await db.watchTransactionsForWallet(ovo.id).first;
      expect(txList, isEmpty);

      // Naikkan ke 100.000 lalu koreksi turun ke 40.000
      await txRepo.adjustBalance(walletId: ovo.id, targetBalance: 100000);
      await txRepo.adjustBalance(walletId: ovo.id, targetBalance: 40000, note: 'Selisih kasir');

      final updatedOvo = await walletRepo.getWalletById(ovo.id);
      expect(updatedOvo?.balance, 40000);

      txList = await db.watchTransactionsForWallet(ovo.id).first;
      expect(txList.length, 2);
      expect(txList.any((tx) => tx.amount == -60000 && tx.note == 'Selisih kasir'), true);
    });

    test('Validasi error pada transaksi, setor, dan tarik tabungan', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');

      await expectLater(
        () => txRepo.recordTransaction(
          walletId: 'unknown-wallet',
          type: TransactionType.topUp,
          amount: 10000,
        ),
        throwsException,
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      await db.insertSavingsGoal(
        SavingsGoalsCompanion.insert(
          id: 'goal-err',
          name: 'Laptop',
          targetAmount: 1000000,
          currentAmount: const Value(30000),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await expectLater(
        () => db.allocateToSavings(goalId: 'goal-err', walletId: cash.id, amount: 0),
        throwsException,
      );
      await expectLater(
        () => db.allocateToSavings(goalId: 'missing-goal', walletId: cash.id, amount: 10000),
        throwsException,
      );
      await expectLater(
        () => db.withdrawFromSavings(goalId: 'goal-err', walletId: cash.id, amount: 50000),
        throwsException,
      );
      await expectLater(
        () => db.withdrawFromSavings(goalId: 'goal-err', walletId: cash.id, amount: 0),
        throwsException,
      );

      await db.deleteSavingsGoal('goal-err');
      expect(await db.getAllSavingsGoals(), isEmpty);
    });

    test('Rencana Bulanan: realisasi tanpa potong dompet, pemetaan kategori, reset, dan hapus', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      final now = DateTime.now().millisecondsSinceEpoch;

      await db.insertMonthlyPlan(
        MonthlyPlansCompanion.insert(
          id: 'plan-invest',
          title: 'Reksadana',
          allocationType: MonthlyPlanType.savingsInvest,
          plannedAmount: 500000,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Realisasi tanpa walletId -> saldo dompet tetap 0, tanpa transaksi
      await db.addMonthlyPlanRealization(planId: 'plan-invest', amount: 100000);
      var plans = await db.getAllMonthlyPlans();
      expect(plans.first.realizedAmount, 100000);
      expect((await db.watchTransactionsForWallet(dana.id).first), isEmpty);

      // Realisasi dengan walletId -> memetakan kategori Tabungan
      await db.addMonthlyPlanRealization(
        planId: 'plan-invest',
        amount: 150000,
        walletId: dana.id,
      );
      final txs = await db.watchTransactionsForWallet(dana.id).first;
      expect(txs.length, 1);
      expect(txs.first.category, TransactionCategory.savings);
      expect((await walletRepo.getWalletById(dana.id))?.balance, -150000);

      // Reset realisasi menjadi 0 lalu hapus
      await db.resetMonthlyPlanRealizations();
      plans = await db.getAllMonthlyPlans();
      expect(plans.first.realizedAmount, 0);

      await db.deleteMonthlyPlan('plan-invest');
      expect(await db.getAllMonthlyPlans(), isEmpty);
    });

    test('WalletRepository.updateSortOrders dan updateWallet memperbarui urutan & data kartu', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      final reversedIds = wallets.reversed.map((w) => w.id).toList();

      await walletRepo.updateSortOrders(reversedIds);
      final reordered = await walletRepo.getAllWallets();
      expect(reordered.map((w) => w.id).toList(), reversedIds);

      final target = reordered.first;
      final ok = await walletRepo.updateWallet(
        WalletsCompanion(
          id: Value(target.id),
          name: const Value('Dompet Kustom'),
          colorHex: Value(target.colorHex),
          maskedLabel: Value(target.maskedLabel),
          androidPackage: Value(target.androidPackage),
          deepLink: Value(target.deepLink),
          balance: Value(target.balance),
          sortOrder: Value(target.sortOrder),
          createdAt: Value(target.createdAt),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      expect(ok, true);
      expect((await walletRepo.getWalletById(target.id))?.name, 'Dompet Kustom');
    });
  });

  group('NotificationParser Tests (Fase 2)', () {
    final sampleWallets = [
      Wallet(
        id: 'w-dana',
        name: 'DANA',
        colorHex: '#108EE9',
        maskedLabel: '•••• 1089',
        androidPackage: 'id.dana',
        deepLink: 'dana://',
        balance: 0,
        sortOrder: 0,
        createdAt: 0,
        updatedAt: 0,
      ),
      Wallet(
        id: 'w-gopay',
        name: 'GoPay',
        colorHex: '#00AED6',
        maskedLabel: '•••• 2580',
        androidPackage: 'com.gojek.app',
        deepLink: 'gojek://',
        balance: 0,
        sortOrder: 1,
        createdAt: 0,
        updatedAt: 0,
      ),
    ];

    test('Parsing notifikasi Top Up DANA berhasil', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Top Up Berhasil',
        text: 'Saldo DANA Anda bertambah Rp50.000 dari Bank BCA',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.parsed);
      expect(result.walletId, 'w-dana');
      expect(result.type, TransactionType.topUp);
      expect(result.amount, 50000);
    });

    test('Parsing notifikasi Pembayaran GoPay berhasil', () {
      final notif = TransactionNotification(
        packageName: 'com.gojek.app',
        title: 'Pembayaran Berhasil',
        text: 'Kamu telah membayar Rp25.000 untuk pesanan GoFood',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.parsed);
      expect(result.walletId, 'w-gopay');
      expect(result.type, TransactionType.expense);
      expect(result.amount, 25000);
    });

    test('Notifikasi promo atau diskon otomatis diabaikan (ignored)', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Promo Diskon 50%',
        text: 'Klaim voucher belanja hingga Rp30.000 sekarang juga!',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ignored);
    });

    test('Notifikasi promo dengan kata berhasil dan top up tetap diabaikan (ignored)', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Selamat! Kamu Berhasil!',
        text: 'Klaim voucher cashback top up Rp50.000 khusus untukmu',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ignored);
    });

    test('Notifikasi ajakan isi saldo / top up non-transaksi diabaikan (ignored)', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Isi Saldo Sekarang!',
        text: 'Yuk top up DANA minimal Rp50.000 dan menangkan undian!',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ignored);
    });

    test('Notifikasi info saldo atau limit non-transaksi dari e-wallet diabaikan (ignored)', () {
      final notif = TransactionNotification(
        packageName: 'com.gojek.app',
        title: 'Info Akun GoPay',
        text: 'Saldo GoPay kamu saat ini Rp150.000',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ignored);
    });

    test('Notifikasi transaksi gagal atau menunggu pembayaran diabaikan (ignored)', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Top Up Gagal',
        text: 'Top up sebesar Rp100.000 gagal diproses',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ignored);
    });

    test('Notifikasi dengan nominal tanpa dompet terdaftar menjadi ambigu (F-12)', () {
      final notif = TransactionNotification(
        packageName: 'com.unknown.bank',
        title: 'Transaksi Sukses',
        text: 'Pembayaran sebesar Rp75.000 telah disetujui',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.ambiguous);
      expect(result.amount, 75000);
    });

    test('ParsedTransaction equality memungkinkan penghapusan pending setelah disetujui', () {
      final ts = DateTime(2026, 12, 17, 10, 0);
      final original = ParsedTransaction(
        status: NotificationParseStatus.ambiguous,
        type: TransactionType.expense,
        amount: 50000,
        note: 'Pembayaran',
        rawTitle: 'Transaksi Sukses',
        rawText: 'Pembayaran Rp50.000',
        timestamp: ts,
      );
      final approvedCopy = ParsedTransaction(
        status: NotificationParseStatus.parsed,
        walletId: 'w-dana',
        type: TransactionType.topUp,
        amount: 50000,
        note: 'Pembayaran',
        rawTitle: 'Transaksi Sukses',
        rawText: 'Pembayaran Rp50.000',
        timestamp: ts,
      );

      expect(original == approvedCopy, true);
      expect(original.hashCode == approvedCopy.hashCode, true);
    });

    test('Mencocokkan dompet berdasarkan nama dompet pada teks jika packageName berbeda', () {
      final notif = TransactionNotification(
        packageName: 'com.bank.bca',
        title: 'Transfer berhasil',
        text: 'Transfer berhasil ke DANA Rp120.000',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.parsed);
      expect(result.walletId, 'w-dana');
      expect(result.type, TransactionType.expense);
      expect(result.amount, 120000);
    });

    test('Ekstraksi nominal dengan akhiran kata rupiah', () {
      final notif = TransactionNotification(
        packageName: 'id.dana',
        title: 'Top Up Berhasil',
        text: 'Saldo bertambah 75.000 rupiah',
        timestamp: DateTime.now(),
      );

      final result = NotificationParser.parse(notif, sampleWallets);
      expect(result.status, NotificationParseStatus.parsed);
      expect(result.amount, 75000);
      expect(result.type, TransactionType.topUp);
    });

    test('Kata kunci generik tanpa indikator selesai dan notifikasi tanpa nominal diabaikan', () {
      final noCompletion = NotificationParser.parse(
        TransactionNotification(
          packageName: 'id.dana',
          title: 'Top up DANA',
          text: 'Isi saldo DANA Rp50.000',
          timestamp: DateTime.now(),
        ),
        sampleWallets,
      );
      final noAmount = NotificationParser.parse(
        TransactionNotification(
          packageName: 'id.dana',
          title: 'Top Up Berhasil',
          text: 'Saldo DANA Anda sudah diperbarui',
          timestamp: DateTime.now(),
        ),
        sampleWallets,
      );

      expect(noCompletion.status, NotificationParseStatus.ignored);
      expect(noAmount.status, NotificationParseStatus.ignored);
    });
  });

  group('AiAgentService Offline Fallback Tests', () {
    test('Advisor offline menghasilkan ringkasan arus kas dan saran kategori terbesar', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const secureStorage = FlutterSecureStorage();
      final settingsRepo = SettingsRepository(prefs, secureStorage);
      final ai = AiAgentService(settingsRepo);

      const snapshot = FinancialSnapshot(
        totalWalletBalance: 1500000,
        monthlyIncome: 3000000,
        monthlyExpense: 1500000,
        totalSaved: 500000,
        totalSavingsTarget: 1000000,
        expenseByCategory: {
          TransactionCategory.food: 900000,
          TransactionCategory.transport: 600000,
        },
        wallets: [],
        savingsGoals: [],
      );

      final reply = await ai.askAdvisor(
        question: 'Kategori apa yang paling boros?',
        snapshot: snapshot,
      );
      expect(reply.usedCloudAi, false);
      expect(reply.text, contains('Makanan & Minuman'));
    });

    test('parseOfflineChatTransaction mencatat pengeluaran & pemasukan via chat tanpa API Key', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final ai = AiAgentService(SettingsRepository(prefs, const FlutterSecureStorage()));

      final wallets = [
        Wallet(
          id: 'w-cash',
          name: 'Uang Cash',
          colorHex: '#059669',
          maskedLabel: 'TUNAI • IDR',
          androidPackage: null,
          deepLink: null,
          balance: 100000,
          sortOrder: 0,
          createdAt: 0,
          updatedAt: 0,
        ),
        Wallet(
          id: 'w-dana',
          name: 'DANA',
          colorHex: '#108EE9',
          maskedLabel: '•••• 1089',
          androidPackage: 'id.dana',
          deepLink: 'dana://',
          balance: 50000,
          sortOrder: 1,
          createdAt: 0,
          updatedAt: 0,
        ),
      ];

      final tx1 = ai.parseOfflineChatTransaction('Beli kopi 25rb pakai cash', wallets);
      expect(tx1, isNotNull);
      expect(tx1!.type, TransactionType.expense);
      expect(tx1.amount, 25000);
      expect(tx1.wallet.id, 'w-cash');
      expect(tx1.category, TransactionCategory.food);

      final tx2 = ai.parseOfflineChatTransaction('Pemasukan gaji 2jt ke DANA', wallets);
      expect(tx2, isNotNull);
      expect(tx2!.type, TransactionType.topUp);
      expect(tx2.amount, 2000000);
      expect(tx2.wallet.id, 'w-dana');
      expect(tx2.category, TransactionCategory.salary);

      final question = ai.parseOfflineChatTransaction('Kategori apa yang paling boros?', wallets);
      expect(question, isNull);

      final transfer = ai.parseOfflineChatTransfer('Transfer 100rb dari DANA ke Uang Cash', wallets);
      expect(transfer, isNotNull);
      expect(transfer!.amount, 100000);
      expect(transfer.fromWallet.id, 'w-dana');
      expect(transfer.toWallet.id, 'w-cash');

      final autoPlans = ai.parseOfflineMonthlyPlans('Buatkan rencana bulanan dari gaji 4jt');
      expect(autoPlans, isNotNull);
      expect(autoPlans!.length, 3);
      expect(autoPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.spend).plannedAmount, 2000000);
      expect(autoPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.obligation).plannedAmount, 1200000);
      expect(autoPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.savingsInvest).plannedAmount, 800000);

      final customPlans = ai.parseOfflineMonthlyPlans(
        'Atur rencana bulanan: spend 1.5jt, tabungan 1jt, tanggungan 500rb',
      );
      expect(customPlans, isNotNull);
      expect(customPlans!.length, 3);
      expect(customPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.spend).plannedAmount, 1500000);
      expect(customPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.savingsInvest).plannedAmount, 1000000);
      expect(customPlans.firstWhere((p) => p.allocationType == MonthlyPlanType.obligation).plannedAmount, 500000);
    });
  });
}
