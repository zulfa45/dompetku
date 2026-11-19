import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../platform/app_launcher.dart';
import '../../platform/notification_parser.dart';
import '../../platform/notification_sync_service.dart';
import '../../platform/notifications.dart';
import '../all_history/all_history_screen.dart';
import '../settings/settings_screen.dart';
import '../wallet_detail/wallet_detail_screen.dart';
import 'add_edit_wallet_screen.dart';
import 'widgets/leather_background.dart';
import 'widgets/pending_notification_dialog.dart';
import 'widgets/wallet_card_stack.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> with WidgetsBindingObserver {
  bool _isNotificationPermissionGranted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
      // Rekonsiliasi antrean notifikasi latar belakang saat kembali dibuka
      ref.read(notificationSyncServiceProvider).reconcilePendingBackgroundNotifications();
    }
  }

  Future<void> _checkPermission() async {
    final granted = await NotificationService().isPermissionGranted();
    if (mounted) {
      setState(() {
        _isNotificationPermissionGranted = granted;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Aktifkan background sync service
    ref.watch(notificationSyncServiceProvider);

    final walletsAsync = ref.watch(walletsStreamProvider);
    final totalBalance = ref.watch(totalBalanceProvider);
    final isHidden = ref.watch(hideBalanceProvider);
    final pendingNotifications = ref.watch(pendingNotificationsProvider);

    // Listener realtime saat ada transaksi notifikasi yang berhasil disinkronisasi otomatis
    ref.listen(autoSyncEventStreamProvider, (_, next) {
      next.whenData((event) {
        final isIncome = event.type == TransactionType.topUp;
        final sign = isIncome ? '+' : '-';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.accentGold, width: 1),
            ),
            content: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: (isIncome ? AppColors.income : AppColors.expense).withValues(alpha: 0.2),
                  child: Icon(
                    isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    color: isIncome ? AppColors.income : AppColors.expense,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        event.isBackgroundReconcile
                            ? '✨ Saldo ${event.walletName} Terupdate (Latar Belakang)'
                            : '⚡ Saldo ${event.walletName} Otomatis Terupdate!',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                      ),
                      Text(
                        '$sign${CurrencyFormatter.format(event.amount)} • ${event.note ?? 'dari notifikasi transaksi'}',
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      });
    });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.5), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentGold.withValues(alpha: 0.2),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'DompetKu',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: AppColors.accentGold.withValues(alpha: 0.5),
                          width: 0.5,
                        ),
                      ),
                      child: const Text(
                        'AUTO-SYNC',
                        style: TextStyle(
                          color: AppColors.lightGold,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Exclusive Multi E-Wallet',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.5),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Riwayat Transaksi',
            icon: const Icon(Icons.receipt_long_rounded),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AllHistoryScreen()),
              );
            },
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings_outlined),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ).then((_) => _checkPermission());
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header Total Saldo Vault Eksklusif
              _buildExclusiveTotalBalanceCard(context, ref, totalBalance, isHidden, walletsAsync),

              // Banner Konfirmasi Notifikasi Ambigu (F-12)
              if (pendingNotifications.isNotEmpty)
                _buildPendingBanner(context, pendingNotifications, walletsAsync),

              // Banner Izin Notifikasi (Jika belum aktif)
              if (!_isNotificationPermissionGranted)
                _buildPermissionBanner(context),

              const SizedBox(height: 6),

              // Konten Utama: Tumpukan Kartu atau Empty State
              Expanded(
                child: walletsAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.accentGold),
                  ),
                  error: (err, stack) => Center(
                    child: Text(
                      'Terjadi kesalahan memuat dompet: $err',
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                  data: (wallets) {
                    if (wallets.isEmpty) {
                      return _buildEmptyState(context);
                    }

                    return WalletCardStack(
                      wallets: wallets,
                      isHidden: isHidden,
                      onCardTapped: (wallet) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => WalletDetailScreen(walletId: wallet.id),
                          ),
                        );
                      },
                      onOpenApp: (wallet) => _handleOpenApp(context, wallet),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const AddEditWalletScreen(),
            ),
          );
        },
        backgroundColor: AppColors.accentGold,
        foregroundColor: Colors.black,
        elevation: 8,
        icon: const Icon(Icons.add_card_rounded, size: 20),
        label: const Text(
          'Tambah Kartu',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
      ),
    );
  }

  Widget _buildExclusiveTotalBalanceCard(
    BuildContext context,
    WidgetRef ref,
    int totalBalance,
    bool isHidden,
    AsyncValue<List<Wallet>> walletsAsync,
  ) {
    final walletCount = walletsAsync.maybeWhen(
      data: (list) => list.length,
      orElse: () => 0,
    );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E2B45),
            AppColors.surface,
            Color(0xFF0A0F1D),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.45),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: AppColors.accentGold.withValues(alpha: 0.08),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -25,
            top: -25,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.accentGold.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.shield_rounded,
                        size: 14,
                        color: AppColors.accentGold,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'TOTAL VAULT BALANCE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                          color: AppColors.lightGold.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ref.read(hideBalanceProvider.notifier).toggle();
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            size: 14,
                            color: AppColors.lightGold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isHidden ? 'Sembunyi' : 'Terlihat',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.format(totalBalance, hide: isHidden),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.8,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$walletCount KARTU E-WALLET',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                  Text(
                    '100% OFFLINE & ENCRYPTED',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AppColors.income.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPendingBanner(
    BuildContext context,
    List<ParsedTransaction> pendingList,
    AsyncValue<List<Wallet>> walletsAsync,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentGold, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.notification_important_rounded, color: AppColors.accentGold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${pendingList.length} Notifikasi Perlu Konfirmasi',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                ),
                Text(
                  '${CurrencyFormatter.format(pendingList.first.amount)} • ${pendingList.first.rawTitle}',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGold,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 32),
            ),
            onPressed: () {
              walletsAsync.whenData((wallets) {
                showDialog(
                  context: context,
                  builder: (_) => PendingNotificationDialog(
                    transaction: pendingList.first,
                    wallets: wallets,
                  ),
                );
              });
            },
            child: const Text('Periksa', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_outlined, color: AppColors.lightGold, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Aktifkan Akses Notifikasi agar saldo terupdate otomatis saat ada transaksi.',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () async {
              await NotificationService().requestPermission();
              await _checkPermission();
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.accentGold,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Aktifkan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated.withValues(alpha: 0.5),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.3), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentGold.withValues(alpha: 0.1),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: const Icon(
                Icons.credit_card_off_rounded,
                size: 64,
                color: AppColors.lightGold,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Dompet Masih Kosong',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tambahkan kartu e-wallet pertama Anda (DANA, OVO, GoPay, ShopeePay, atau lainnya) untuk mulai mencatat saldo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.white60, height: 1.4),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AddEditWalletScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add_card_rounded),
              label: const Text('Tambah Kartu Pertama'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
                elevation: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleOpenApp(BuildContext context, Wallet wallet) async {
    final result = await AppLauncher.launchWallet(
      deepLink: wallet.deepLink,
      androidPackage: wallet.androidPackage,
      walletName: wallet.name,
    );

    if (!context.mounted) return;

    if (result.status == AppLaunchStatus.notInstalled) {
      _showAppNotInstalledDialog(context, wallet);
    } else if (result.status == AppLaunchStatus.error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _showAppNotInstalledDialog(BuildContext context, Wallet wallet) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.info_outline_rounded, color: AppColors.accentGold, size: 36),
        title: Text('Aplikasi ${wallet.name} Tidak Terpasang'),
        content: Text(
          'Aplikasi ${wallet.name} (paket: ${wallet.androidPackage ?? 'belum diatur'}) tidak ditemukan di HP ini.\n\nApakah Anda ingin membuka Google Play Store untuk memasangnya?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          if (wallet.androidPackage != null && wallet.androidPackage!.isNotEmpty)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                AppLauncher.openPlayStore(wallet.androidPackage!);
              },
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('Buka Play Store'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: Colors.black,
              ),
            ),
        ],
      ),
    );
  }
}
