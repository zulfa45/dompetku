import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants.dart';
import '../data/providers.dart';
import '../data/repositories/transaction_repository.dart';
import '../data/repositories/wallet_repository.dart';
import 'notification_parser.dart';
import 'notifications.dart';

/// Notifier untuk mengelola transaksi ambigu yang membutuhkan konfirmasi pengguna (F-12)
class PendingNotificationsNotifier extends StateNotifier<List<ParsedTransaction>> {
  PendingNotificationsNotifier() : super([]);

  void addPending(ParsedTransaction tx) {
    state = [...state, tx];
  }

  void removePending(ParsedTransaction tx) {
    state = state.where((item) => item != tx).toList();
  }

  void clear() {
    state = [];
  }
}

final pendingNotificationsProvider =
    StateNotifierProvider<PendingNotificationsNotifier, List<ParsedTransaction>>((ref) {
  return PendingNotificationsNotifier();
});

/// Event transaksi otomatis yang berhasil diproses untuk menampilkan feedback visual / snackbar
class AutoSyncEvent {
  final String walletName;
  final String type;
  final int amount;
  final String? note;
  final DateTime timestamp;
  final bool isBackgroundReconcile;

  const AutoSyncEvent({
    required this.walletName,
    required this.type,
    required this.amount,
    this.note,
    required this.timestamp,
    this.isBackgroundReconcile = false,
  });
}

final autoSyncEventStreamProvider = StreamProvider<AutoSyncEvent>((ref) {
  final syncService = ref.watch(notificationSyncServiceProvider);
  return syncService.syncEvents;
});

/// Layanan utama sinkronisasi otomatis notifikasi (Real-Time & Background Persistent Reconcile)
class NotificationSyncService {
  final NotificationService _notificationService;
  final WalletRepository _walletRepo;
  final TransactionRepository _txRepo;
  final Ref _ref;

  final _syncEventController = StreamController<AutoSyncEvent>.broadcast();
  Stream<AutoSyncEvent> get syncEvents => _syncEventController.stream;

  StreamSubscription<TransactionNotification>? _subscription;

  // Cache deduplikasi pesan dalam jendela 15 detik
  final Map<String, int> _processedDedupeCache = {};

  NotificationSyncService(
    this._notificationService,
    this._walletRepo,
    this._txRepo,
    this._ref,
  ) {
    _startListening();
    // Sinkronisasi otomatis seluruh transaksi yang masuk saat aplikasi tertutup
    reconcilePendingBackgroundNotifications();
  }

  void _startListening() {
    _subscription = _notificationService.notificationStream.listen(
      (notification) async {
        await _processIncomingNotification(notification);
      },
      onError: (err) {
        debugPrint('Error pada stream notifikasi: $err');
      },
    );
  }

  /// Memproses seluruh antrean transaksi yang tertangkap saat aplikasi ditutup
  Future<int> reconcilePendingBackgroundNotifications() async {
    final pendingList = await _notificationService.getPendingBackgroundNotifications();
    if (pendingList.isEmpty) return 0;

    final wallets = await _walletRepo.getAllWallets();
    if (wallets.isEmpty) return 0;

    final processedIds = <String>[];
    int syncedCount = 0;

    for (final notif in pendingList) {
      if (notif.id != null) processedIds.add(notif.id!);

      final dedupeKey = '${notif.packageName}:${notif.title}:${notif.text}';
      final notifTime = notif.timestamp.millisecondsSinceEpoch;
      if (_processedDedupeCache.containsKey(dedupeKey)) {
        final lastTime = _processedDedupeCache[dedupeKey]!;
        if ((notifTime - lastTime).abs() < 15000) {
          continue;
        }
      }
      _processedDedupeCache[dedupeKey] = notifTime;

      var parsed = NotificationParser.parse(notif, wallets);
      if (parsed.status == NotificationParseStatus.ambiguous) {
        parsed = await _ref.read(aiAgentServiceProvider).validateNotification(
              notification: notif,
              availableWallets: wallets,
              localParsed: parsed,
            );
      }
      if (parsed.status == NotificationParseStatus.parsed && parsed.walletId != null) {
        // Catat mutasi dengan waktu ASLI (postTime) saat notifikasi tiba
        await _txRepo.recordTransaction(
          walletId: parsed.walletId!,
          type: parsed.type,
          amount: parsed.amount,
          note: parsed.note,
          source: TransactionSource.notification,
          timestamp: parsed.timestamp,
        );

        syncedCount++;

        _syncEventController.add(
          AutoSyncEvent(
            walletName: parsed.walletName ?? 'Dompet',
            type: parsed.type,
            amount: parsed.amount,
            note: parsed.note,
            timestamp: parsed.timestamp,
            isBackgroundReconcile: true,
          ),
        );
      } else if (parsed.status == NotificationParseStatus.ambiguous) {
        _ref.read(pendingNotificationsProvider.notifier).addPending(parsed);
      }
    }

    // Bersihkan dari disk antrean latar belakang
    if (processedIds.isNotEmpty) {
      await _notificationService.clearPendingBackgroundNotifications(processedIds);
    }

    return syncedCount;
  }

  Future<void> _processIncomingNotification(TransactionNotification notification) async {
    // 1. Cek duplikasi berdasarkan paket + judul + isi dalam 15 detik terakhir
    final now = DateTime.now().millisecondsSinceEpoch;
    final dedupeKey = '${notification.packageName}:${notification.title}:${notification.text}';
    if (_processedDedupeCache.containsKey(dedupeKey)) {
      final lastTime = _processedDedupeCache[dedupeKey]!;
      if (now - lastTime < 15000) {
        return;
      }
    }
    _processedDedupeCache[dedupeKey] = now;

    // Bersihkan cache lama di atas 60 detik
    _processedDedupeCache.removeWhere((_, time) => now - time > 60000);

    // 2. Ambil daftar dompet terkini
    final wallets = await _walletRepo.getAllWallets();
    if (wallets.isEmpty) return;

    // 3. Parsing notifikasi (dengan validasi AI Agent jika ambigu)
    var parsed = NotificationParser.parse(notification, wallets);
    if (parsed.status == NotificationParseStatus.ambiguous) {
      parsed = await _ref.read(aiAgentServiceProvider).validateNotification(
            notification: notification,
            availableWallets: wallets,
            localParsed: parsed,
          );
    }

    if (parsed.status == NotificationParseStatus.parsed && parsed.walletId != null) {
      // Skenario F-11: Transaksi pasti -> sinkronisasi otomatis langsung!
      await _txRepo.recordTransaction(
        walletId: parsed.walletId!,
        type: parsed.type,
        amount: parsed.amount,
        note: parsed.note,
        source: TransactionSource.notification,
        timestamp: parsed.timestamp,
      );

      _syncEventController.add(
        AutoSyncEvent(
          walletName: parsed.walletName ?? 'Dompet',
          type: parsed.type,
          amount: parsed.amount,
          note: parsed.note,
          timestamp: parsed.timestamp,
        ),
      );
    } else if (parsed.status == NotificationParseStatus.ambiguous) {
      // Skenario F-12: Ambigu -> masukkan ke antrian konfirmasi pengguna
      _ref.read(pendingNotificationsProvider.notifier).addPending(parsed);
    }

    // Bersihkan item ini dari antrean latar belakang jika ada ID
    if (notification.id != null) {
      await _notificationService.clearPendingBackgroundNotifications([notification.id!]);
    }
  }

  /// Menyetujui transaksi ambigu setelah diverifikasi pengguna
  Future<void> approveAmbiguousTransaction(ParsedTransaction tx, String walletId) async {
    final wallets = await _walletRepo.getAllWallets();
    final wallet = wallets.firstWhere((w) => w.id == walletId);

    await _txRepo.recordTransaction(
      walletId: walletId,
      type: tx.type,
      amount: tx.amount,
      note: tx.note,
      source: TransactionSource.notification,
      timestamp: tx.timestamp,
    );

    _ref.read(pendingNotificationsProvider.notifier).removePending(tx);

    _syncEventController.add(
      AutoSyncEvent(
        walletName: wallet.name,
        type: tx.type,
        amount: tx.amount,
        note: tx.note,
        timestamp: tx.timestamp,
      ),
    );
  }

  /// Mengabaikan transaksi ambigu
  void rejectAmbiguousTransaction(ParsedTransaction tx) {
    _ref.read(pendingNotificationsProvider.notifier).removePending(tx);
  }

  void dispose() {
    _subscription?.cancel();
    _syncEventController.close();
  }
}

final notificationSyncServiceProvider = Provider<NotificationSyncService>((ref) {
  final notificationService = NotificationService();
  final walletRepo = ref.watch(walletRepositoryProvider);
  final txRepo = ref.watch(transactionRepositoryProvider);

  final service = NotificationSyncService(
    notificationService,
    walletRepo,
    txRepo,
    ref,
  );

  ref.onDispose(() => service.dispose());
  return service;
});
