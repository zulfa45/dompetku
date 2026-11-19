import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:android_intent_plus/android_intent.dart';

enum AppLaunchStatus {
  success,
  notInstalled,
  error,
}

class AppLauncherResult {
  final AppLaunchStatus status;
  final String message;

  AppLauncherResult({required this.status, required this.message});
}

class AppLauncher {
  /// Membuka aplikasi e-wallet berdasarkan skema deep link atau nama paket Android
  static Future<AppLauncherResult> launchWallet({
    String? deepLink,
    String? androidPackage,
    String walletName = 'E-Wallet',
  }) async {
    // 1. Coba Deep Link terlebih dahulu jika tersedia
    if (deepLink != null && deepLink.trim().isNotEmpty) {
      try {
        final uri = Uri.parse(deepLink.trim());
        if (await canLaunchUrl(uri)) {
          final launched = await launchUrl(
            uri,
            mode: LaunchMode.externalNonBrowserApplication,
          );
          if (launched) {
            return AppLauncherResult(
              status: AppLaunchStatus.success,
              message: 'Aplikasi $walletName berhasil dibuka via deep link.',
            );
          }
        }
      } catch (e) {
        debugPrint('Gagal membuka deep link ($deepLink): $e');
      }
    }

    // 2. Jika deep link gagal atau tidak ada, buka lewat Android Intent berdasarkan androidPackage
    if (kIsWeb) {
      return AppLauncherResult(
        status: AppLaunchStatus.error,
        message: 'Buka App tidak didukung di Web browser.',
      );
    }

    if (Platform.isAndroid && androidPackage != null && androidPackage.trim().isNotEmpty) {
      try {
        final intent = AndroidIntent(
          action: 'android.intent.action.MAIN',
          category: 'android.intent.category.LAUNCHER',
          package: androidPackage.trim(),
        );

        // Coba jalankan intent
        await intent.launch();
        return AppLauncherResult(
          status: AppLaunchStatus.success,
          message: 'Aplikasi $walletName berhasil dibuka.',
        );
      } catch (e) {
        debugPrint('Gagal meluncurkan paket Android ($androidPackage): $e');
        return AppLauncherResult(
          status: AppLaunchStatus.notInstalled,
          message: 'Aplikasi $walletName ($androidPackage) tidak ditemukan atau belum terpasang di perangkat ini.',
        );
      }
    }

    return AppLauncherResult(
      status: AppLaunchStatus.notInstalled,
      message: 'Tidak dapat membuka aplikasi $walletName. Paket aplikasi belum diatur atau belum terpasang.',
    );
  }

  /// Membuka halaman aplikasi di Google Play Store
  static Future<bool> openPlayStore(String androidPackage) async {
    if (androidPackage.trim().isEmpty) return false;

    final marketUri = Uri.parse('market://details?id=${androidPackage.trim()}');
    final webUri = Uri.parse('https://play.google.com/store/apps/details?id=${androidPackage.trim()}');

    try {
      if (await canLaunchUrl(marketUri)) {
        return await launchUrl(marketUri, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(webUri)) {
        return await launchUrl(webUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Gagal membuka Play Store: $e');
    }
    return false;
  }
}
