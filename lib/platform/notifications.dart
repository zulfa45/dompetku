import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Payload data notifikasi yang diterima dari sistem Android
class TransactionNotification {
  final String? id;
  final String packageName;
  final String title;
  final String text;
  final DateTime timestamp;

  const TransactionNotification({
    this.id,
    required this.packageName,
    required this.title,
    required this.text,
    required this.timestamp,
  });

  factory TransactionNotification.fromMap(Map<dynamic, dynamic> map) {
    final rawTimestamp = map['timestamp'];
    DateTime date;
    if (rawTimestamp is int) {
      date = DateTime.fromMillisecondsSinceEpoch(rawTimestamp);
    } else {
      date = DateTime.now();
    }

    return TransactionNotification(
      id: map['id']?.toString(),
      packageName: map['packageName']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      timestamp: date,
    );
  }
}

/// Layanan Komunikasi Antara Flutter dan Android Native NotificationListenerService
class NotificationService {
  static const MethodChannel _methodChannel = MethodChannel('com.dompetku/notifications');
  static const EventChannel _eventChannel = EventChannel('com.dompetku/notification_events');

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  Stream<TransactionNotification>? _stream;

  /// Stream notifikasi realtime saat aplikasi sedang aktif di layar
  Stream<TransactionNotification> get notificationStream {
    if (!kIsWeb && Platform.isAndroid) {
      _stream ??= _eventChannel
          .receiveBroadcastStream()
          .where((event) => event is Map)
          .map((event) => TransactionNotification.fromMap(event as Map<dynamic, dynamic>));
      return _stream!;
    }
    return const Stream.empty();
  }

  /// Memeriksa apakah izin Akses Notifikasi Android sudah diberikan pengguna
  Future<bool> isPermissionGranted() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final bool? result = await _methodChannel.invokeMethod<bool>('isPermissionGranted');
      return result ?? false;
    } catch (e) {
      debugPrint('Gagal memeriksa izin notifikasi: $e');
      return false;
    }
  }

  /// Membuka halaman Pengaturan Akses Notifikasi di Android
  Future<void> requestPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod('requestPermission');
    } catch (e) {
      debugPrint('Gagal membuka pengaturan notifikasi: $e');
    }
  }

  /// Mengambil seluruh antrean notifikasi yang tersimpan di disk lokal saat aplikasi tertutup
  Future<List<TransactionNotification>> getPendingBackgroundNotifications() async {
    if (kIsWeb || !Platform.isAndroid) return [];
    try {
      final List<dynamic>? list = await _methodChannel.invokeMethod('getPendingBackgroundNotifications');
      if (list == null) return [];
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => TransactionNotification.fromMap(m))
          .toList();
    } catch (e) {
      debugPrint('Gagal mengambil notifikasi latar belakang: $e');
      return [];
    }
  }

  /// Menghapus notifikasi yang sudah diproses dari antrean latar belakang
  Future<void> clearPendingBackgroundNotifications([List<String>? ids]) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod('clearPendingBackgroundNotifications', {'ids': ids});
    } catch (e) {
      debugPrint('Gagal menghapus antrean notifikasi latar belakang: $e');
    }
  }
}
