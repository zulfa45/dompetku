import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../wallet/widgets/leather_background.dart';

class AllHistoryScreen extends ConsumerStatefulWidget {
  const AllHistoryScreen({super.key});

  @override
  ConsumerState<AllHistoryScreen> createState() => _AllHistoryScreenState();
}

class _AllHistoryScreenState extends ConsumerState<AllHistoryScreen> {
  String? _selectedWalletId;
  String? _selectedType; // null = semua, top_up, expense, adjustment

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final walletsAsync = ref.watch(walletsStreamProvider);
    final isHidden = ref.watch(hideBalanceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Semua Riwayat Transaksi'),
        actions: [
          IconButton(
            tooltip: isHidden ? 'Tampilkan Angka' : 'Sembunyikan Angka',
            icon: Icon(
              isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: AppColors.lightGold,
            ),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(hideBalanceProvider.notifier).toggle();
            },
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Filter Bar Eksklusif
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Filter Dompet
                    walletsAsync.maybeWhen(
                      data: (wallets) {
                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: const Text('Semua Dompet'),
                                  selected: _selectedWalletId == null,
                                  selectedColor: AppColors.accentGold.withValues(alpha: 0.25),
                                  checkmarkColor: AppColors.lightGold,
                                  onSelected: (_) => setState(() => _selectedWalletId = null),
                                ),
                              ),
                              ...wallets.map((w) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    label: Text(w.name),
                                    selected: _selectedWalletId == w.id,
                                    selectedColor: AppColors.accentGold.withValues(alpha: 0.25),
                                    checkmarkColor: AppColors.lightGold,
                                    onSelected: (sel) => setState(() => _selectedWalletId = sel ? w.id : null),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      },
                      orElse: () => const SizedBox.shrink(),
                    ),

                    const SizedBox(height: 8),

                    // Filter Tipe Transaksi
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('Semua'),
                              selected: _selectedType == null,
                              selectedColor: Colors.white24,
                              onSelected: (_) => setState(() => _selectedType = null),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('Pengeluaran'),
                              selected: _selectedType == TransactionType.expense,
                              selectedColor: AppColors.expense.withValues(alpha: 0.25),
                              onSelected: (sel) => setState(() => _selectedType = sel ? TransactionType.expense : null),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('Top Up'),
                              selected: _selectedType == TransactionType.topUp,
                              selectedColor: AppColors.income.withValues(alpha: 0.25),
                              onSelected: (sel) => setState(() => _selectedType = sel ? TransactionType.topUp : null),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('Penyesuaian'),
                              selected: _selectedType == TransactionType.adjustment,
                              selectedColor: AppColors.adjustment.withValues(alpha: 0.25),
                              onSelected: (sel) => setState(() => _selectedType = sel ? TransactionType.adjustment : null),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Daftar Transaksi Gabungan
              Expanded(
                child: transactionsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accentGold)),
                  error: (err, _) => Center(child: Text('Error: $err')),
                  data: (allTransactions) {
                    final filtered = allTransactions.where((tx) {
                      if (_selectedWalletId != null && tx.walletId != _selectedWalletId) {
                        return false;
                      }
                      if (_selectedType != null && tx.type != _selectedType) {
                        return false;
                      }
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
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
                              child: const Icon(Icons.search_off_rounded, size: 44, color: Colors.white30),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tidak ada transaksi yang cocok',
                              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }

                    final walletMap = <String, Wallet>{};
                    walletsAsync.whenData((wallets) {
                      for (final w in wallets) {
                        walletMap[w.id] = w;
                      }
                    });

                    return ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(left: 16, right: 16, top: 4, bottom: 28),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final tx = filtered[index];
                        final wallet = walletMap[tx.walletId];
                        return _buildLuxuryTransactionTile(context, tx, wallet, isHidden);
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
  }

  Widget _buildLuxuryTransactionTile(BuildContext context, Transaction tx, Wallet? wallet, bool isHidden) {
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tx.note?.isNotEmpty == true ? tx.note! : TransactionType.getLabel(tx.type),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (wallet != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.15), width: 0.5),
                        ),
                        child: Text(
                          wallet.name,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.lightGold),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(dateString, style: const TextStyle(fontSize: 11, color: Colors.white54)),
              ],
            ),
          ),
          const SizedBox(width: 10),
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
}
