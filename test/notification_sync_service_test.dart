import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/core/constants.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/platform/notification_parser.dart';
import 'package:dompetku/platform/notification_sync_service.dart';
import 'package:dompetku/platform/notifications.dart';

class _FakeNotificationService implements NotificationService {
  final StreamController<TransactionNotification> controller =
      StreamController<TransactionNotification>.broadcast();
  List<TransactionNotification> pendingQueue = [];
  final List<List<String>?> clearedHistory = [];
  bool permissionGranted = true;

  @override
  Stream<TransactionNotification> get notificationStream => controller.stream;

  @override
  Future<bool> isPermissionGranted() async => permissionGranted;

  @override
  Future<void> requestPermission() async {}

  @override
  Future<List<TransactionNotification>> getPendingBackgroundNotifications() async {
    return List.unmodifiable(pendingQueue);
  }

  @override
  Future<void> clearPendingBackgroundNotifications([List<String>? ids]) async {
    clearedHistory.add(ids);
    if (ids == null || ids.isEmpty) {
      pendingQueue.clear();
    } else {
      final idSet = ids.toSet();
      pendingQueue.removeWhere((n) => n.id != null && idSet.contains(n.id));
    }
  }

  void dispose() {
    controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TransactionNotification.fromMap Tests', () {
    test('Mem-parsing map lengkap termasuk timestamp integer', () {
      final ts = DateTime(2026, 12, 10, 22, 15).millisecondsSinceEpoch;
      final notif = TransactionNotification.fromMap({
        'id': 'n-1',
        'packageName': 'id.dana',
        'title': 'Top Up Berhasil',
        'text': 'Saldo DANA Anda bertambah Rp50.000',
        'timestamp': ts,
      });

      expect(notif.id, 'n-1');
      expect(notif.packageName, 'id.dana');
      expect(notif.title, 'Top Up Berhasil');
      expect(notif.text, 'Saldo DANA Anda bertambah Rp50.000');
      expect(notif.timestamp.millisecondsSinceEpoch, ts);
    });

    test('Menggunakan default aman saat field kosong atau timestamp bukan int', () {
      final before = DateTime.now().millisecondsSinceEpoch;
      final notif = TransactionNotification.fromMap({'timestamp': 'invalid'});
      final after = DateTime.now().millisecondsSinceEpoch;

      expect(notif.id, isNull);
      expect(notif.packageName, '');
      expect(notif.title, '');
      expect(notif.text, '');
      expect(notif.timestamp.millisecondsSinceEpoch, inInclusiveRange(before, after));
    });
  });

  group('PendingNotificationsNotifier Tests', () {
    test('Menambah, menghapus satu item, dan mengosongkan antrean', () {
      final notifier = PendingNotificationsNotifier();
      final ts1 = DateTime(2026, 12, 1, 9, 0);
      final ts2 = DateTime(2026, 12, 1, 10, 0);

      final tx1 = ParsedTransaction(
        status: NotificationParseStatus.ambiguous,
        amount: 10000,
        rawTitle: 'Transaksi 1',
        rawText: 'Bayar Rp10.000',
        timestamp: ts1,
      );
      final tx2 = ParsedTransaction(
        status: NotificationParseStatus.ambiguous,
        amount: 20000,
        rawTitle: 'Transaksi 2',
        rawText: 'Bayar Rp20.000',
        timestamp: ts2,
      );

      notifier.addPending(tx1);
      notifier.addPending(tx2);
      expect(notifier.state.length, 2);

      notifier.removePending(tx1);
      expect(notifier.state, [tx2]);

      notifier.clear();
      expect(notifier.state, isEmpty);
    });
  });

  group('NotificationSyncService Integration Unit Tests', () {
    late AppDatabase db;
    late _FakeNotificationService fakeNotif;
    late ProviderContainer container;
    late NotificationSyncService syncService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultWallets();

      fakeNotif = _FakeNotificationService();
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(db),
          notificationSyncServiceProvider.overrideWith((ref) {
            final service = NotificationSyncService(
              fakeNotif,
              ref.watch(walletRepositoryProvider),
              ref.watch(transactionRepositoryProvider),
              ref,
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      syncService = container.read(notificationSyncServiceProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    tearDown(() async {
      container.dispose();
      fakeNotif.dispose();
      await db.close();
    });

    test('Stream notifikasi real-time memperbarui saldo, mencatat sumber notifikasi, dan memancarkan event', () async {
      final events = <AutoSyncEvent>[];
      final sub = syncService.syncEvents.listen(events.add);

      final eventTime = DateTime(2026, 12, 18, 12, 30);
      fakeNotif.controller.add(
        TransactionNotification(
          id: 'bg-1',
          packageName: 'id.dana',
          title: 'Top Up Berhasil',
          text: 'Saldo DANA Anda bertambah Rp100.000',
          timestamp: eventTime,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final wallets = await db.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      expect(dana.balance, 100000);

      final txs = await db.watchTransactionsForWallet(dana.id).first;
      expect(txs.length, 1);
      expect(txs.first.source, TransactionSource.notification);
      expect(txs.first.createdAt, eventTime.millisecondsSinceEpoch);

      expect(events.length, 1);
      expect(events.first.walletName, 'DANA');
      expect(events.first.amount, 100000);
      expect(events.first.isBackgroundReconcile, false);
      expect(fakeNotif.clearedHistory.last, ['bg-1']);

      await sub.cancel();
    });

    test('Deduplikasi 15 detik mencegah pencatatan ganda untuk notifikasi identik', () async {
      final now = DateTime.now();
      fakeNotif.controller.add(
        TransactionNotification(
          id: 'dup-1',
          packageName: 'com.gojek.app',
          title: 'Pembayaran Berhasil',
          text: 'Kamu telah membayar Rp25.000',
          timestamp: now,
        ),
      );
      fakeNotif.controller.add(
        TransactionNotification(
          id: 'dup-2',
          packageName: 'com.gojek.app',
          title: 'Pembayaran Berhasil',
          text: 'Kamu telah membayar Rp25.000',
          timestamp: now.add(const Duration(seconds: 2)),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final gopay = (await db.getAllWallets()).firstWhere((w) => w.name == 'GoPay');
      expect(gopay.balance, -25000);
      expect((await db.watchTransactionsForWallet(gopay.id).first).length, 1);
    });

    test('Rekonsiliasi latar belakang menjaga timestamp asli, deduplikasi 15 detik, dan membersihkan antrean', () async {
      final events = <AutoSyncEvent>[];
      final sub = syncService.syncEvents.listen(events.add);

      final t1 = DateTime(2026, 12, 17, 22, 0, 0);
      final t1Duplicate = DateTime(2026, 12, 17, 22, 0, 5);
      final t2Later = DateTime(2026, 12, 17, 22, 1, 0);

      fakeNotif.pendingQueue = [
        TransactionNotification(
          id: 'q-1',
          packageName: 'ovo.id',
          title: 'Top Up Berhasil',
          text: 'Saldo OVO bertambah Rp40.000',
          timestamp: t1,
        ),
        TransactionNotification(
          id: 'q-2',
          packageName: 'ovo.id',
          title: 'Top Up Berhasil',
          text: 'Saldo OVO bertambah Rp40.000',
          timestamp: t1Duplicate,
        ),
        TransactionNotification(
          id: 'q-3',
          packageName: 'ovo.id',
          title: 'Top Up Berhasil',
          text: 'Saldo OVO bertambah Rp40.000',
          timestamp: t2Later,
        ),
      ];

      final syncedCount = await syncService.reconcilePendingBackgroundNotifications();
      expect(syncedCount, 2);

      final ovo = (await db.getAllWallets()).firstWhere((w) => w.name == 'OVO');
      expect(ovo.balance, 80000);

      final txs = await db.watchTransactionsForWallet(ovo.id).first;
      expect(txs.length, 2);
      expect(txs.map((t) => t.createdAt).toList(), [
        t2Later.millisecondsSinceEpoch,
        t1.millisecondsSinceEpoch,
      ]);

      expect(events.length, 2);
      expect(events.every((e) => e.isBackgroundReconcile), true);
      expect(fakeNotif.pendingQueue, isEmpty);

      await sub.cancel();
    });

    test('Notifikasi ambigu masuk ke antrean konfirmasi lalu bisa disetujui atau diabaikan', () async {
      final events = <AutoSyncEvent>[];
      final sub = syncService.syncEvents.listen(events.add);

      final ts1 = DateTime(2026, 12, 18, 9, 0);
      final ts2 = DateTime(2026, 12, 18, 9, 5);

      fakeNotif.controller.add(
        TransactionNotification(
          id: 'amb-1',
          packageName: 'com.unknown.bank',
          title: 'Transaksi Sukses',
          text: 'Pembayaran sebesar Rp75.000 telah disetujui',
          timestamp: ts1,
        ),
      );
      fakeNotif.controller.add(
        TransactionNotification(
          id: 'amb-2',
          packageName: 'com.unknown.bank',
          title: 'Transaksi Sukses 2',
          text: 'Pembayaran sebesar Rp30.000 telah disetujui',
          timestamp: ts2,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      var pending = container.read(pendingNotificationsProvider);
      expect(pending.length, 2);

      final wallets = await db.getAllWallets();
      final shopeepay = wallets.firstWhere((w) => w.name == 'ShopeePay');

      await syncService.approveAmbiguousTransaction(pending.first, shopeepay.id);
      pending = container.read(pendingNotificationsProvider);
      expect(pending.length, 1);

      final updatedShopeePay = await db.getWalletById(shopeepay.id);
      expect(updatedShopeePay?.balance, -75000);
      expect(events.length, 1);
      expect(events.first.walletName, 'ShopeePay');

      syncService.rejectAmbiguousTransaction(pending.first);
      expect(container.read(pendingNotificationsProvider), isEmpty);

      await sub.cancel();
    });
  });
}
