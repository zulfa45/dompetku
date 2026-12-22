import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../wallet/widgets/leather_background.dart';

enum _DateRangeFilter { all, today, last7Days, thisMonth }

class AllHistoryScreen extends ConsumerStatefulWidget {
  const AllHistoryScreen({super.key});

  @override
  ConsumerState<AllHistoryScreen> createState() => _AllHistoryScreenState();
}

class _AllHistoryScreenState extends ConsumerState<AllHistoryScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedWalletId;
  String? _selectedType;
  _DateRangeFilter _dateFilter = _DateRangeFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Transaction> _applyFilters(
    List<Transaction> allTransactions,
    Map<String, Wallet> walletMap,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final last7Start = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final monthStart = DateTime(now.year, now.month, 1).millisecondsSinceEpoch;
    final query = _searchQuery.trim().toLowerCase();

    return allTransactions.where((tx) {
      if (_selectedWalletId != null && tx.walletId != _selectedWalletId) return false;
      if (_selectedType != null && tx.type != _selectedType) return false;

      if (_dateFilter == _DateRangeFilter.today && tx.createdAt < todayStart) return false;
      if (_dateFilter == _DateRangeFilter.last7Days && tx.createdAt < last7Start) return false;
      if (_dateFilter == _DateRangeFilter.thisMonth && tx.createdAt < monthStart) return false;

      if (query.isNotEmpty) {
        final walletName = walletMap[tx.walletId]?.name.toLowerCase() ?? '';
        final note = (tx.note ?? '').toLowerCase();
        final category = tx.category.toLowerCase();
        if (!walletName.contains(query) && !note.contains(query) && !category.contains(query)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _exportCsvToClipboard(
    BuildContext context,
    List<Transaction> filtered,
    Map<String, Wallet> walletMap,
  ) async {
    final buffer = StringBuffer();
    buffer.writeln('Tanggal,Dompet,Tipe,Kategori,Nominal,Sumber,Catatan');
    for (final tx in filtered) {
      final dt = DateFormat('yyyy-MM-dd HH:mm').format(
        DateTime.fromMillisecondsSinceEpoch(tx.createdAt),
      );
      final walletName = walletMap[tx.walletId]?.name ?? 'Dompet';
      final noteSafe = (tx.note ?? '').replaceAll('"', '""');
      buffer.writeln(
        '"$dt","$walletName","${TransactionType.getLabel(tx.type)}","${tx.category}",${tx.amount},"${tx.source}","$noteSafe"',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${filtered.length} transaksi disalin ke Clipboard (format CSV).'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final walletsAsync = ref.watch(walletsStreamProvider);
    final isHidden = ref.watch(hideBalanceProvider);

    final walletMap = <String, Wallet>{};
    walletsAsync.whenData((wallets) {
      for (final w in wallets) {
        walletMap[w.id] = w;
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat & Audit Mutasi'),
        actions: [
          transactionsAsync.maybeWhen(
            data: (allTx) {
              final filtered = _applyFilters(allTx, walletMap);
              return IconButton(
                tooltip: 'Salin Laporan CSV',
                icon: const Icon(Icons.download_rounded, color: AppColors.lightGold),
                onPressed: filtered.isEmpty
                    ? null
                    : () => _exportCsvToClipboard(context, filtered, walletMap),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
          IconButton(
            tooltip: isHidden ? 'Tampilkan Angka' : 'Sembunyikan Angka',
            icon: Icon(
              isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: AppColors.lightGold,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(hideBalanceProvider.notifier).toggle();
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Filter & Search Bar
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Cari catatan, kategori, atau dompet...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 10),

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
                                  selectedColor: AppColors.accentEmerald.withValues(alpha: 0.25),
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
                                    selectedColor: AppColors.accentEmerald.withValues(alpha: 0.25),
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

                    // Filter Tipe & Rentang Tanggal
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildTypeChip('Semua', null, Colors.white24),
                          _buildTypeChip('Pengeluaran', TransactionType.expense, AppColors.expense.withValues(alpha: 0.25)),
                          _buildTypeChip('Top Up', TransactionType.topUp, AppColors.income.withValues(alpha: 0.25)),
                          _buildTypeChip('Penyesuaian', TransactionType.adjustment, AppColors.adjustment.withValues(alpha: 0.25)),
                          const SizedBox(width: 8),
                          _buildDateChip('Hari Ini', _DateRangeFilter.today),
                          _buildDateChip('7 Hari', _DateRangeFilter.last7Days),
                          _buildDateChip('Bulan Ini', _DateRangeFilter.thisMonth),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Daftar Transaksi
              Expanded(
                child: transactionsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accentEmerald)),
                  error: (err, _) => Center(child: Text('Error: $err')),
                  data: (allTransactions) {
                    final filtered = _applyFilters(allTransactions, walletMap);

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

                    int sumIncome = 0;
                    int sumExpense = 0;
                    for (final tx in filtered) {
                      if (tx.type == TransactionType.topUp) {
                        sumIncome += tx.amount;
                      } else if (tx.type == TransactionType.expense) {
                        sumExpense += tx.amount;
                      }
                    }

                    return Column(
                      children: [
                        // Ringkasan Hasil Filter
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${filtered.length} transaksi',
                                style: const TextStyle(fontSize: 12, color: Colors.white60),
                              ),
                              Row(
                                children: [
                                  Text(
                                    isHidden ? '+••••' : '+${CurrencyFormatter.format(sumIncome)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.income,
                                    ),
                                  ),
                                  const Text('  •  ', style: TextStyle(color: Colors.white38)),
                                  Text(
                                    isHidden ? '-••••' : '-${CurrencyFormatter.format(sumExpense)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.expense,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(left: 16, right: 16, top: 4, bottom: 28),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final tx = filtered[index];
                              final wallet = walletMap[tx.walletId];
                              return _buildTransactionTile(context, tx, wallet, isHidden);
                            },
                          ),
                        ),
                      ],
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

  Widget _buildTypeChip(String label, String? type, Color selectedColor) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _selectedType == type,
        selectedColor: selectedColor,
        onSelected: (sel) => setState(() => _selectedType = (type == null || !sel) ? null : type),
      ),
    );
  }

  Widget _buildDateChip(String label, _DateRangeFilter range) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _dateFilter == range,
        selectedColor: AppColors.accentEmerald.withValues(alpha: 0.25),
        onSelected: (sel) => setState(() => _dateFilter = sel ? range : _DateRangeFilter.all),
      ),
    );
  }

  Widget _buildTransactionTile(BuildContext context, Transaction tx, Wallet? wallet, bool isHidden) {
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        wallet?.name ?? 'Dompet',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.lightGold),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tx.category,
                      style: const TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  (tx.note != null && tx.note!.isNotEmpty) ? tx.note! : TransactionType.getLabel(tx.type),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  dateString,
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                isHidden ? '••••••••' : '$sign${CurrencyFormatter.format(tx.amount)}',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _confirmDeleteTransaction(context, tx, wallet),
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.delete_outline_rounded, size: 17, color: Colors.white38),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTransaction(BuildContext context, Transaction tx, Wallet? wallet) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus & Rollback Saldo?'),
        content: Text(
          'Transaksi sebesar ${CurrencyFormatter.format(tx.amount.abs())} pada ${wallet?.name ?? 'dompet'} akan dihapus, dan saldo dompet otomatis dikembalikan ke kondisi sebelumnya.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(transactionRepositoryProvider).deleteTransaction(tx.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Transaksi dihapus dan saldo dikembalikan.')),
                );
              }
            },
            child: const Text('Hapus & Rollback'),
          ),
        ],
      ),
    );
  }
}
