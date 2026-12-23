import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
import '../transaction/add_transaction_dialog.dart';
import '../transaction/transfer_dialog.dart';
import '../wallet_detail/wallet_detail_screen.dart';
import 'add_edit_wallet_screen.dart';
import 'widgets/leather_background.dart';
import 'widgets/pending_notification_dialog.dart';
import 'widgets/pocket_card_holder.dart';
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

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat Pagi!';
    if (hour < 15) return 'Selamat Siang!';
    if (hour < 18) return 'Selamat Sore!';
    return 'Selamat Malam!';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(notificationSyncServiceProvider);

    final walletsAsync = ref.watch(walletsStreamProvider);
    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final totalBalance = ref.watch(totalBalanceProvider);
    final isHidden = ref.watch(hideBalanceProvider);
    final pendingNotifications = ref.watch(pendingNotificationsProvider);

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
              side: const BorderSide(color: AppColors.accentEmerald, width: 1),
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
      body: LeatherBackground(
        child: SafeArea(
          child: walletsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.accentEmerald),
            ),
            error: (err, _) => Center(
              child: Text(
                'Terjadi kesalahan memuat dompet: $err',
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
            data: (wallets) {
              if (wallets.isEmpty) {
                return _buildEmptyState(context);
              }

              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(top: 10, bottom: 110),
                children: [
                  // 1. HEADER SAPAAN & PENGATURAN
                  _buildHeader(context),

                  const SizedBox(height: 14),

                  // 2. POCKET CARD HOLDER (KLIK UNTUK MUNCULKAN SEMUA E-WALLET TERHUBUNG)
                  PocketCardHolder(
                    wallets: wallets,
                    totalBalance: totalBalance,
                    isHidden: isHidden,
                    onToggleHide: () => ref.read(hideBalanceProvider.notifier).toggle(),
                    onTapPocket: () => _showConnectedWalletsSheet(context, isHidden),
                  ),

                  const SizedBox(height: 18),

                  // 3. 4 TOMBOL AKSI CEPAT BULAT
                  _buildQuickActionsRow(context, wallets, isHidden),

                  // Banner Konfirmasi Notifikasi Ambigu
                  if (pendingNotifications.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildPendingBanner(context, pendingNotifications, walletsAsync),
                  ],

                  // Banner Izin Notifikasi
                  if (!_isNotificationPermissionGranted) ...[
                    const SizedBox(height: 10),
                    _buildPermissionBanner(context),
                  ],

                  const SizedBox(height: 22),

                  // 4. TRANSAKSI TERBARU
                  _buildRecentTransactionsSection(
                    context,
                    transactionsAsync,
                    wallets,
                    isHidden,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.55), width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accentEmerald.withValues(alpha: 0.2),
                  blurRadius: 10,
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getGreeting(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Text(
                  'DompetKu Vault',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(10),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const SettingsScreen()))
                  .then((_) => _checkPermission());
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsRow(BuildContext context, List<Wallet> wallets, bool isHidden) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildQuickActionCircle(
            icon: Icons.swap_horiz_rounded,
            label: 'Transfer',
            onTap: () {
              if (wallets.length < 2) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Minimal butuh 2 dompet untuk melakukan transfer.')),
                );
                return;
              }
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => TransferDialog(wallets: wallets),
              );
            },
          ),
          _buildQuickActionCircle(
            icon: Icons.south_west_rounded,
            label: 'Masuk',
            onTap: () => _pickWalletAndAddTx(context, wallets, TransactionType.topUp),
          ),
          _buildQuickActionCircle(
            icon: Icons.north_east_rounded,
            label: 'Keluar',
            onTap: () => _pickWalletAndAddTx(context, wallets, TransactionType.expense),
          ),
          _buildQuickActionCircle(
            icon: Icons.account_balance_wallet_outlined,
            label: 'E-Wallet',
            onTap: () => _showConnectedWalletsSheet(context, isHidden),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCircle({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(
                  color: AppColors.accentEmerald.withValues(alpha: 0.22),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Menampilkan modal / bottom sheet berisi seluruh kartu e-wallet & Uang Cash yang terhubung
  void _showConnectedWalletsSheet(BuildContext context, bool isHidden) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 380),
        reverseDuration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollController) {
            return Consumer(
              builder: (context, ref, _) {
                final walletsValue = ref.watch(walletsStreamProvider).valueOrNull ?? [];
                final hiddenState = ref.watch(hideBalanceProvider);

                return Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'E-Wallet & Dompet Terhubung',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                '${walletsValue.length} kartu aktif • Ketuk kartu untuk aksi',
                                style: const TextStyle(fontSize: 12, color: Colors.white60),
                              ),
                            ],
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const AddEditWalletScreen()),
                              );
                            },
                            icon: const Icon(Icons.add_card_rounded, size: 16),
                            label: const Text('Tambah'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Colors.white10),
                    Expanded(
                      child: WalletCardStack(
                        wallets: walletsValue,
                        isHidden: hiddenState,
                        onCardTapped: (wallet) {
                          Navigator.of(sheetCtx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WalletDetailScreen(walletId: wallet.id),
                            ),
                          );
                        },
                        onAddTransaction: (wallet) {
                          Navigator.of(sheetCtx).pop();
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => AddTransactionDialog(wallet: wallet),
                          );
                        },
                        onOpenApp: (wallet) => _handleOpenApp(context, wallet),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildRecentTransactionsSection(
    BuildContext context,
    AsyncValue<List<Transaction>> transactionsAsync,
    List<Wallet> wallets,
    bool isHidden,
  ) {
    final walletMap = {for (final w in wallets) w.id: w};

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Transaksi Terbaru',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AllHistoryScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 14, color: Colors.white70),
                      SizedBox(width: 5),
                      Text(
                        'Semua',
                        style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          transactionsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: AppColors.accentEmerald),
            ),
            error: (e, _) => Text('Gagal memuat riwayat: $e'),
            data: (txList) {
              if (txList.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: const Text(
                    'Belum ada transaksi tercatat. Gunakan tombol Masuk/Keluar atau aktifkan Auto-Sync notifikasi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                );
              }

              final recent = txList.take(5).toList();
              return Column(
                children: recent.map((tx) {
                  final wallet = walletMap[tx.walletId];
                  final isIncome = tx.type == TransactionType.topUp ||
                      (tx.type == TransactionType.adjustment && tx.amount >= 0);
                  final color = tx.type == TransactionType.adjustment
                      ? AppColors.adjustment
                      : (isIncome ? AppColors.accentEmerald : Colors.white);
                  final sign = tx.type == TransactionType.topUp
                      ? '+'
                      : tx.type == TransactionType.expense
                          ? '-'
                          : (tx.amount >= 0 ? '+' : '');
                  final date = DateTime.fromMillisecondsSinceEpoch(tx.createdAt);

                  return InkWell(
                    onTap: wallet == null
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => WalletDetailScreen(walletId: wallet.id),
                              ),
                            );
                          },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.045),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: (isIncome ? AppColors.income : AppColors.expense).withValues(alpha: 0.14),
                            ),
                            child: Icon(
                              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
                              color: isIncome ? AppColors.accentEmerald : AppColors.expense,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (tx.note != null && tx.note!.isNotEmpty)
                                      ? tx.note!
                                      : (wallet?.name ?? TransactionType.getLabel(tx.type)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${wallet?.name ?? 'Dompet'} • ${DateFormat('dd MMM, HH:mm', 'id_ID').format(date)}',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.55),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                isHidden
                                    ? '••••••••'
                                    : '$sign${CurrencyFormatter.format(tx.amount.abs())}',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tx.category,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  void _pickWalletAndAddTx(BuildContext context, List<Wallet> wallets, String type) {
    if (wallets.length == 1) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => AddTransactionDialog(wallet: wallets.first, initialType: type),
      );
      return;
    }

    Wallet selected = wallets.first;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(type == TransactionType.topUp ? 'Pilih Dompet Pemasukan' : 'Pilih Dompet Pengeluaran'),
          content: DropdownButtonFormField<Wallet>(
            value: selected,
            items: wallets.map((w) => DropdownMenuItem(value: w, child: Text(w.name))).toList(),
            onChanged: (val) {
              if (val != null) setState(() => selected = val);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTransactionDialog(wallet: selected, initialType: type),
                );
              },
              child: const Text('Lanjut'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingBanner(
    BuildContext context,
    List<ParsedTransaction> pendingList,
    AsyncValue<List<Wallet>> walletsAsync,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentEmerald, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.notification_important_rounded, color: AppColors.accentEmerald, size: 22),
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
              backgroundColor: AppColors.accentEmerald,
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
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.7),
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
              foregroundColor: AppColors.accentEmerald,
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
                border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.3), width: 1),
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
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tambahkan kartu e-wallet atau Uang Cash pertama Anda untuk mulai mencatat saldo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.white60, height: 1.4),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AddEditWalletScreen()),
                );
              },
              icon: const Icon(Icons.add_card_rounded),
              label: const Text('Tambah Kartu Pertama'),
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
        SnackBar(content: Text(result.message), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _showAppNotInstalledDialog(BuildContext context, Wallet wallet) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.info_outline_rounded, color: AppColors.accentEmerald, size: 36),
        title: Text('Aplikasi ${wallet.name} Tidak Terpasang'),
        content: Text(
          'Aplikasi ${wallet.name} (paket: ${wallet.androidPackage ?? 'belum diatur'}) tidak ditemukan di HP ini.\n\nApakah Anda ingin membuka Google Play Store untuk memasangnya?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          if (wallet.androidPackage != null && wallet.androidPackage!.isNotEmpty)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                AppLauncher.openPlayStore(wallet.androidPackage!);
              },
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('Buka Play Store'),
            ),
        ],
      ),
    );
  }
}
