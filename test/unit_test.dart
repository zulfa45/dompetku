import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dompetku/core/currency_formatter.dart';
import 'package:dompetku/core/crypto_utils.dart';
import 'package:dompetku/core/constants.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:dompetku/data/repositories/transaction_repository.dart';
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
    });

    test('Parse string berformat Rupiah menjadi integer', () {
      expect(CurrencyFormatter.parse('150.000'), 150000);
      expect(CurrencyFormatter.parse('Rp 500.000'), 500000);
      expect(CurrencyFormatter.parse('abc'), 0);
      expect(CurrencyFormatter.parse(''), 0);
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

    test('Seed awal menghasilkan 4 dompet bawaan', () async {
      await db.seedDefaultWallets();
      final wallets = await walletRepo.getAllWallets();
      expect(wallets.length, 4);
      expect(wallets.map((w) => w.name).toList(), containsAll(['DANA', 'OVO', 'GoPay', 'ShopeePay']));
      expect(wallets.every((w) => w.balance == 0), true);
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
  });
}
