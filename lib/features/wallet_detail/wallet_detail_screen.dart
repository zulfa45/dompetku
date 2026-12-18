import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../platform/app_launcher.dart';
import '../transaction/add_transaction_dialog.dart';
import '../transaction/edit_balance_dialog.dart';
import '../wallet/add_edit_wallet_screen.dart';
import '../wallet/widgets/leather_background.dart';
import '../wallet/widgets/wallet_card_widget.dart';

class WalletDetailScreen extends ConsumerWidget {
  final String walletId;

  const WalletDetailScreen({super.key, required this.walletId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(walletDetailStreamProvider(walletId));
    final transactionsAsync = ref.watch(walletTransactionsStreamProvider(walletId));
    final isHidden = ref.watch(hideBalanceProvider);

    return walletAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.accentGold)),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Detail Kartu')),
        body: Center(child: Text('Error: $err')),
      ),
      data: (wallet) {
        if (wallet == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Kartu Dihapus')),
            body: const Center(child: Text('Kartu ini sudah tidak ada.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text(
                  wallet.name,
                  style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4), width: 0.5),
                  ),
                  child: const Text(
                    'DETAIL',
                    style: TextStyle(color: AppColors.lightGold, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Edit Kartu',
                icon: const Icon(Icons.edit_outlined),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AddEditWalletScreen(existingWallet: wallet),
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: LeatherBackground(
            child: SafeArea(
              child: Column(
                children: [
                  // Bagian Atas: Kartu Fisik Besar & Tombol Aksi Mewah
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Column(
                      children: [
                        // Kartu ATM Besar
                        WalletCardWidget(
                          wallet: wallet,
                          isHidden: isHidden,
                          isSelected: true,
                          showOpenButton: false,
                        ),

                        const SizedBox(height: 18),

                        // Tombol Aksi Cepat
                        Builder(
                          builder: (context) {
                            final hasExternalApp =
                                (wallet.androidPackage?.trim().isNotEmpty ?? false) ||
                                    (wallet.deepLink?.trim().isNotEmpty ?? false);
                            return Row(
                              children: [
                                if (hasExternalApp) ...[
                                  // Tombol Buka App (Paling Menonjol Emas)
                                  Expanded(
                                    flex: 3,
                                    child: ElevatedButton.icon(
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        _handleOpenApp(context, wallet);
                                      },
                                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                      label: const Text('Buka App'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.accentGold,
                                        foregroundColor: Colors.black,
                                        elevation: 6,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                // Tombol Catat Transaksi
                                Expanded(
                                  flex: 3,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      _openAddTransaction(context, wallet);
                                    },
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Transaksi'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: hasExternalApp
                                          ? AppColors.surfaceElevated
                                          : AppColors.accentGold,
                                      foregroundColor:
                                          hasExternalApp ? Colors.white : Colors.black,
                                      side: hasExternalApp
                                          ? BorderSide(color: Colors.white.withValues(alpha: 0.15))
                                          : null,
                                      elevation: hasExternalApp ? 2 : 6,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                  ),
                                ),
                            const SizedBox(width: 8),
                            // Tombol Koreksi / Edit Saldo
                            IconButton.filledTonal(
                              tooltip: 'Koreksi Saldo Langsung',
                              icon: const Icon(Icons.tune_rounded, color: AppColors.lightGold),
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.surfaceElevated,
                                side: BorderSide(color: AppColors.accentGold.withValues(alpha: 0.3)),
                                padding: const EdgeInsets.all(14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                _openEditBalance(context, wallet);
                              },
                            ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Header Riwayat
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.history_rounded, size: 18, color: AppColors.accentGold),
                            const SizedBox(width: 8),
                            const Text(
                              'Riwayat Transaksi',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ref.read(hideBalanceProvider.notifier).toggle();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                              size: 18,
                              color: AppColors.lightGold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // List Transaksi
                  Expanded(
                    child: transactionsAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(color: AppColors.accentGold),
                      ),
                      error: (err, _) => Center(child: Text('Error: $err')),
                      data: (transactions) {
                        if (transactions.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.receipt_long_rounded,
                                    size: 42,
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Belum ada riwayat transaksi',
                                  style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Gunakan tombol "Transaksi" untuk mencatat pengeluaran atau top up.',
                                  style: TextStyle(color: Colors.white38, fontSize: 12),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          );
                        }

                        return ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 28, top: 4),
                          itemCount: transactions.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final tx = transactions[index];
                            return _buildTransactionCard(context, tx, isHidden);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTransactionCard(BuildContext context, Transaction tx, bool isHidden) {
    final isTopUp = tx.type == TransactionType.topUp;
    final isExpense = tx.type == TransactionType.expense;

    Color color;
    IconData icon;
    String sign = '';

    if (isTopUp) {
      color = AppColors.income;
      icon = Icons.arrow_downward_rounded;
      sign = '+';
    } else if (isExpense) {
      color = AppColors.expense;
      icon = Icons.arrow_upward_rounded;
      sign = '-';
    } else {
      color = AppColors.adjustment;
      icon = Icons.sync_alt_rounded;
      sign = tx.amount >= 0 ? '+' : '';
    }

    final date = DateTime.fromMillisecondsSinceEpoch(tx.createdAt);
    final dateString = DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(date);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.07),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.note?.isNotEmpty == true ? tx.note! : TransactionType.getLabel(tx.type),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(dateString, style: const TextStyle(fontSize: 11, color: Colors.white54)),
                    if (tx.source == TransactionSource.notification) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('Notifikasi', style: TextStyle(fontSize: 9, color: AppColors.lightGold)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Text(
            isHidden ? '••••••••' : '$sign${CurrencyFormatter.format(tx.amount.abs())}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  void _openAddTransaction(BuildContext context, Wallet wallet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTransactionDialog(wallet: wallet),
    );
  }

  void _openEditBalance(BuildContext context, Wallet wallet) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => EditBalanceDialog(wallet: wallet),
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
    } else if (result.status == AppLaunchStatus.error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message), backgroundColor: Colors.redAccent),
      );
    }
  }
}
