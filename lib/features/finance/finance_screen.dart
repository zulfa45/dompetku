import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../transaction/add_transaction_dialog.dart';
import '../wallet/widgets/leather_background.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  bool _showIncomeChart = false;
  int _selectedBarIndex = 5; // Default ke bulan terbaru (index ke-5 dari 6 bulan)

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(financialSnapshotProvider);
    final transactions = ref.watch(allTransactionsStreamProvider).valueOrNull ?? [];
    final isHidden = ref.watch(hideBalanceProvider);
    final wallets = snapshot.wallets;

    final sortedCategories = snapshot.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analitik & Keuangan'),
        actions: [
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
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              // 1. GRAFIK ANALITIK PEMASUKAN / PENGELUARAN (6 BULAN TERAKHIR)
              _buildAnalyticsChartCard(transactions, isHidden),

              const SizedBox(height: 16),

              // 2. KARTU ARUS KAS BULAN INI
              _buildCashflowCard(snapshot, isHidden),

              const SizedBox(height: 16),

              // 2. AKSI CEPAT CATAT TRANSAKSI
              if (wallets.isNotEmpty)
                ElevatedButton.icon(
                  onPressed: () => _pickWalletAndAddTransaction(context, wallets),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  label: const Text('Catat Pemasukan / Pengeluaran'),
                ),

              const SizedBox(height: 22),

              // 3. KANTONG TABUNGAN (SAVINGS GOALS)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.savings_rounded, color: AppColors.accentGold, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Kantong Tabungan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _showCreateGoalDialog(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.accentGold),
                    label: const Text(
                      'Buat Target',
                      style: TextStyle(color: AppColors.accentGold, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (snapshot.savingsGoals.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.account_balance_wallet_outlined, size: 36, color: Colors.white30),
                      const SizedBox(height: 8),
                      const Text(
                        'Belum ada target tabungan',
                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pisahkan dana darurat atau target impian dari saldo e-wallet maupun Uang Cash Anda.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                )
              else
                ...snapshot.savingsGoals.map(
                  (goal) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildSavingsGoalCard(context, ref, goal, wallets, isHidden),
                  ),
                ),

              const SizedBox(height: 22),

              // 3B. RENCANA BULANAN (ALOKASI SPEND, TABUNGAN/INVESTASI, TANGGUNGAN)
              _buildMonthlyPlanSection(context, ref, snapshot, wallets, isHidden),

              const SizedBox(height: 22),

              // 4. PENGELUARAN PER KATEGORI BULAN INI
              const Row(
                children: [
                  Icon(Icons.pie_chart_outline_rounded, color: AppColors.accentGold, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Pengeluaran per Kategori (Bulan Ini)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (sortedCategories.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: const Text(
                    'Belum ada pengeluaran tercatat di bulan ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    children: sortedCategories.map((entry) {
                      final ratio = snapshot.monthlyExpense > 0
                          ? (entry.value / snapshot.monthlyExpense).clamp(0.0, 1.0)
                          : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  entry.key,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${CurrencyFormatter.format(entry.value, hide: isHidden)} (${(ratio * 100).toStringAsFixed(0)}%)',
                                  style: const TextStyle(
                                    color: AppColors.lightGold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                backgroundColor: Colors.white10,
                                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.expense),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _safeDateFormat(String pattern, DateTime date) {
    try {
      return DateFormat(pattern, 'id_ID').format(date);
    } catch (_) {
      return DateFormat(pattern).format(date);
    }
  }

  Widget _buildAnalyticsChartCard(List<Transaction> transactions, bool isHidden) {
    final now = DateTime.now();
    final targetType = _showIncomeChart ? TransactionType.topUp : TransactionType.expense;

    // Hitung total 6 bulan terakhir (index 0 = 5 bulan lalu, index 5 = bulan ini)
    final months = List.generate(6, (i) => DateTime(now.year, now.month - (5 - i), 1));
    final totals = List<int>.filled(6, 0);

    for (final tx in transactions) {
      if (tx.type != targetType) continue;
      final dt = DateTime.fromMillisecondsSinceEpoch(tx.createdAt);
      for (int i = 0; i < 6; i++) {
        if (dt.year == months[i].year && dt.month == months[i].month) {
          totals[i] += tx.amount;
          break;
        }
      }
    }

    final maxVal = totals.reduce((a, b) => a > b ? a : b);
    final activeIndex = _selectedBarIndex.clamp(0, 5);
    final activeTotal = totals[activeIndex];
    final activeMonthLabel = _safeDateFormat('MMM yyyy', months[activeIndex]);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toggle Pemasukan / Pengeluaran seperti di gambar referensi
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showIncomeChart = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: _showIncomeChart
                            ? AppColors.accentEmerald.withValues(alpha: 0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        border: _showIncomeChart
                            ? Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.6))
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          'Pemasukan',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _showIncomeChart ? Colors.white : Colors.white54,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showIncomeChart = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: !_showIncomeChart
                            ? AppColors.accentEmerald.withValues(alpha: 0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        border: !_showIncomeChart
                            ? Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.6))
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          'Pengeluaran',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: !_showIncomeChart ? Colors.white : Colors.white54,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _showIncomeChart ? 'Total Pemasukan' : 'Total Pengeluaran',
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isHidden
                        ? '••••••••'
                        : '${_showIncomeChart ? '+' : '-'}${CurrencyFormatter.format(activeTotal)}',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _showIncomeChart ? AppColors.accentEmerald : Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  activeMonthLabel,
                  style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Bar Chart 6 Bulan dengan floating tooltip pada bar aktif
          SizedBox(
            height: 146,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(6, (i) {
                final val = totals[i];
                final isSelected = i == activeIndex;
                final ratio = maxVal > 0 ? (val / maxVal).clamp(0.10, 1.0) : 0.10;
                final barHeight = 86.0 * ratio;
                final monthShort = _safeDateFormat('MMM', months[i]);
                final compactVal = isHidden
                    ? '•••'
                    : val >= 1000000
                        ? '${(val / 1000000).toStringAsFixed(1)}jt'
                        : val >= 1000
                            ? '${(val / 1000).round()}rb'
                            : '$val';

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedBarIndex = i);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedOpacity(
                          opacity: isSelected ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.65)),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.accentEmerald.withValues(alpha: 0.25),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: Text(
                              compactVal,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          height: barHeight,
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: isSelected
                                  ? [
                                      AppColors.accentEmerald,
                                      AppColors.accentEmerald.withValues(alpha: 0.35),
                                    ]
                                  : [
                                      AppColors.accentEmerald.withValues(alpha: 0.35),
                                      AppColors.accentEmerald.withValues(alpha: 0.08),
                                    ],
                            ),
                            border: isSelected
                                ? Border.all(color: AppColors.lightGold.withValues(alpha: 0.7), width: 1)
                                : null,
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: AppColors.accentEmerald.withValues(alpha: 0.25),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          monthShort,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? Colors.white : Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashflowCard(dynamic snapshot, bool isHidden) {
    final net = snapshot.netCashflow as int;
    final netColor = net >= 0 ? AppColors.income : AppColors.expense;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF143C31), AppColors.surface, Color(0xFF071713)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ARUS KAS BULAN INI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: AppColors.lightGold.withValues(alpha: 0.9),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: netColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  net >= 0 ? 'SURPLUS' : 'DEFISIT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: netColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.format(net, hide: isHidden, showSign: true),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: netColor,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMiniStat(
                  label: 'Pemasukan',
                  value: CurrencyFormatter.format(snapshot.monthlyIncome, hide: isHidden),
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.income,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniStat(
                  label: 'Pengeluaran',
                  value: CurrencyFormatter.format(snapshot.monthlyExpense, hide: isHidden),
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final dayOfMonth = DateTime.now().day.clamp(1, 31);
              final avgDailyExpense = ((snapshot.monthlyExpense as int) / dayOfMonth).round();
              final runwayDays = avgDailyExpense > 0
                  ? ((snapshot.totalWalletBalance as int) / avgDailyExpense).floor()
                  : null;
              return Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Rata-rata Harian', style: TextStyle(color: Colors.white54, fontSize: 10)),
                          const SizedBox(height: 2),
                          Text(
                            '${CurrencyFormatter.format(avgDailyExpense, hide: isHidden)}/hari',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Ketahanan Saldo', style: TextStyle(color: Colors.white54, fontSize: 10)),
                          const SizedBox(height: 2),
                          Text(
                            runwayDays == null ? 'Stabil' : '$runwayDays hari lagi',
                            style: TextStyle(
                              color: (runwayDays != null && runwayDays < 14)
                                  ? Colors.orangeAccent
                                  : AppColors.accentEmerald,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Tabungan Terkumpul',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  CurrencyFormatter.format(snapshot.totalSaved, hide: isHidden),
                  style: const TextStyle(
                    color: AppColors.accentGold,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsGoalCard(
    BuildContext context,
    WidgetRef ref,
    SavingsGoal goal,
    List<Wallet> wallets,
    bool isHidden,
  ) {
    final progress = goal.targetAmount > 0
        ? (goal.currentAmount / goal.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final pctText = '${(progress * 100).toStringAsFixed(0)}%';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  goal.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              Text(
                pctText,
                style: const TextStyle(
                  color: AppColors.accentGold,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => _confirmDeleteGoal(context, ref, goal),
                child: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.white38),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${CurrencyFormatter.format(goal.currentAmount, hide: isHidden)} / ${CurrencyFormatter.format(goal.targetAmount, hide: isHidden)}',
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white10,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.income),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: wallets.isEmpty
                      ? null
                      : () => _showSavingsTransferDialog(
                            context,
                            ref,
                            goal: goal,
                            wallets: wallets,
                            isDeposit: true,
                          ),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Setor'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    foregroundColor: AppColors.income,
                    side: BorderSide(color: AppColors.income.withValues(alpha: 0.5)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: wallets.isEmpty || goal.currentAmount <= 0
                      ? null
                      : () => _showSavingsTransferDialog(
                            context,
                            ref,
                            goal: goal,
                            wallets: wallets,
                            isDeposit: false,
                          ),
                  icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                  label: const Text('Tarik'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    foregroundColor: AppColors.lightGold,
                    side: BorderSide(color: AppColors.accentGold.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _pickWalletAndAddTransaction(BuildContext context, List<Wallet> wallets) {
    Wallet selected = wallets.first;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Pilih Dompet / Cash'),
          content: DropdownButtonFormField<Wallet>(
            value: selected,
            items: wallets
                .map((w) => DropdownMenuItem(value: w, child: Text(w.name)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => selected = val);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTransactionDialog(wallet: selected),
                );
              },
              child: const Text('Lanjut'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateGoalDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Target Tabungan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Tabungan',
                hintText: 'Misal: Dana Darurat, Liburan',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Target Nominal (Rp)',
                prefixText: 'Rp ',
              ),
              onChanged: (val) {
                final formatted = CurrencyFormatter.formatInput(val);
                if (formatted != val) {
                  targetCtrl.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target = CurrencyFormatter.parse(targetCtrl.text);
              if (name.isEmpty || target <= 0) return;

              final now = DateTime.now().millisecondsSinceEpoch;
              await ref.read(databaseProvider).insertSavingsGoal(
                    SavingsGoalsCompanion.insert(
                      id: const Uuid().v4(),
                      name: name,
                      targetAmount: target,
                      currentAmount: const drift.Value(0),
                      createdAt: now,
                      updatedAt: now,
                    ),
                  );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showSavingsTransferDialog(
    BuildContext context,
    WidgetRef ref, {
    required SavingsGoal goal,
    required List<Wallet> wallets,
    required bool isDeposit,
  }) {
    Wallet selectedWallet = wallets.first;
    final amountCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(isDeposit ? 'Setor ke ${goal.name}' : 'Tarik dari ${goal.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Wallet>(
                value: selectedWallet,
                decoration: InputDecoration(
                  labelText: isDeposit ? 'Sumber Dana' : 'Tujuan Dana',
                ),
                items: wallets
                    .map((w) => DropdownMenuItem(value: w, child: Text(w.name)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => selectedWallet = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal (Rp)',
                  prefixText: 'Rp ',
                ),
                onChanged: (val) {
                  final formatted = CurrencyFormatter.formatInput(val);
                  if (formatted != val) {
                    amountCtrl.value = TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(offset: formatted.length),
                    );
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final amount = CurrencyFormatter.parse(amountCtrl.text);
                if (amount <= 0) return;

                try {
                  final db = ref.read(databaseProvider);
                  if (isDeposit) {
                    await db.allocateToSavings(
                      goalId: goal.id,
                      walletId: selectedWallet.id,
                      amount: amount,
                    );
                  } else {
                    await db.withdrawFromSavings(
                      goalId: goal.id,
                      walletId: selectedWallet.id,
                      amount: amount,
                    );
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(e.toString())),
                    );
                  }
                }
              },
              child: Text(isDeposit ? 'Setor' : 'Tarik'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteGoal(BuildContext context, WidgetRef ref, SavingsGoal goal) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Target Tabungan?'),
        content: Text('Target "${goal.name}" akan dihapus dari daftar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(databaseProvider).deleteSavingsGoal(goal.id);
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyPlanSection(
    BuildContext context,
    WidgetRef ref,
    dynamic snapshot,
    List<Wallet> wallets,
    bool isHidden,
  ) {
    final plans = snapshot.monthlyPlans as List<MonthlyPlan>;
    int totalPlanned = 0;
    int spendPlanned = 0;
    int investPlanned = 0;
    int obligationPlanned = 0;

    for (final p in plans) {
      totalPlanned += p.plannedAmount;
      if (p.allocationType == MonthlyPlanType.spend) {
        spendPlanned += p.plannedAmount;
      } else if (p.allocationType == MonthlyPlanType.savingsInvest) {
        investPlanned += p.plannedAmount;
      } else {
        obligationPlanned += p.plannedAmount;
      }
    }

    final unallocated = (snapshot.monthlyIncome as int) - totalPlanned;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.calendar_month_rounded, color: AppColors.accentGold, size: 20),
                SizedBox(width: 8),
                Text(
                  'Rencana Bulanan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => _showTemplate503020Dialog(context, ref, snapshot.monthlyIncome),
                  child: const Text(
                    '50/30/20',
                    style: TextStyle(color: AppColors.lightGold, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showCreateMonthlyPlanDialog(context, ref),
                  icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.accentGold),
                  label: const Text(
                    'Pos',
                    style: TextStyle(color: AppColors.accentGold, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Ringkasan Alokasi Bulanan
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Rencana Dialokasikan:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(
                    CurrencyFormatter.format(totalPlanned, hide: isHidden),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Sisa dari Pemasukan Bulan Ini:', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  Text(
                    CurrencyFormatter.format(unallocated, hide: isHidden, showSign: true),
                    style: TextStyle(
                      color: unallocated >= 0 ? AppColors.income : AppColors.expense,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _buildPlanPill('Spend', spendPlanned, AppColors.adjustment, isHidden),
                  const SizedBox(width: 6),
                  _buildPlanPill('Tabung/Invest', investPlanned, AppColors.income, isHidden),
                  const SizedBox(width: 6),
                  _buildPlanPill('Tanggungan', obligationPlanned, AppColors.expense, isHidden),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        if (plans.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: const Text(
              'Belum ada pos rencana bulanan. Tekan "+ Pos" atau gunakan template "50/30/20" untuk membagi uang spend, tabungan/investasi, dan tanggungan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          )
        else
          ...plans.map((plan) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildMonthlyPlanCard(context, ref, plan, wallets, isHidden),
              )),
      ],
    );
  }

  Widget _buildPlanPill(String label, int amount, Color color, bool isHidden) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(
              CurrencyFormatter.format(amount, hide: isHidden),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthlyPlanCard(
    BuildContext context,
    WidgetRef ref,
    MonthlyPlan plan,
    List<Wallet> wallets,
    bool isHidden,
  ) {
    final color = plan.allocationType == MonthlyPlanType.savingsInvest
        ? AppColors.income
        : plan.allocationType == MonthlyPlanType.obligation
            ? AppColors.expense
            : AppColors.adjustment;
    final progress = plan.plannedAmount > 0
        ? (plan.realizedAmount / plan.plannedAmount).clamp(0.0, 1.0)
        : 0.0;
    final remaining = plan.plannedAmount - plan.realizedAmount;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  plan.allocationType == MonthlyPlanType.savingsInvest
                      ? 'TABUNG / INVEST'
                      : plan.allocationType == MonthlyPlanType.obligation
                          ? 'TANGGUNGAN'
                          : 'SPEND',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  plan.title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              InkWell(
                onTap: () => ref.read(databaseProvider).deleteMonthlyPlan(plan.id),
                child: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.white38),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${CurrencyFormatter.format(plan.realizedAmount, hide: isHidden)} / ${CurrencyFormatter.format(plan.plannedAmount, hide: isHidden)}',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
              Text(
                remaining >= 0
                    ? 'Sisa ${CurrencyFormatter.format(remaining, hide: isHidden)}'
                    : 'Lebih ${CurrencyFormatter.format(remaining.abs(), hide: isHidden)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: remaining >= 0 ? Colors.white60 : Colors.redAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _showRealizePlanDialog(context, ref, plan, wallets),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: const Text('Catat Realisasi'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                foregroundColor: color,
                side: BorderSide(color: color.withValues(alpha: 0.5)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateMonthlyPlanDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String selectedType = MonthlyPlanType.spend;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final activeColor = selectedType == MonthlyPlanType.savingsInvest
              ? AppColors.income
              : selectedType == MonthlyPlanType.obligation
                  ? AppColors.expense
                  : AppColors.adjustment;

          void addQuickAmount(int val) {
            final current = CurrencyFormatter.parse(amountCtrl.text);
            final next = current + val;
            final formatted = CurrencyFormatter.formatInput(next.toString());
            amountCtrl.value = TextEditingValue(
              text: formatted,
              selection: TextSelection.collapsed(offset: formatted.length),
            );
            setState(() {});
          }

          return Container(
            padding: EdgeInsets.only(
              top: 14,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tambah Pos Rencana Bulanan',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          Text(
                            'Atur batas spend, tabungan/investasi, atau tanggungan',
                            style: TextStyle(fontSize: 12, color: Colors.white60),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Jenis Alokasi',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildAllocationSelector(
                        label: 'Spend',
                        subtitle: 'Bisa dipakai',
                        icon: Icons.shopping_bag_outlined,
                        color: AppColors.adjustment,
                        isSelected: selectedType == MonthlyPlanType.spend,
                        onTap: () => setState(() => selectedType = MonthlyPlanType.spend),
                      ),
                      const SizedBox(width: 8),
                      _buildAllocationSelector(
                        label: 'Tabung',
                        subtitle: '& Investasi',
                        icon: Icons.trending_up_rounded,
                        color: AppColors.income,
                        isSelected: selectedType == MonthlyPlanType.savingsInvest,
                        onTap: () => setState(() => selectedType = MonthlyPlanType.savingsInvest),
                      ),
                      const SizedBox(width: 8),
                      _buildAllocationSelector(
                        label: 'Tanggungan',
                        subtitle: 'Kewajiban',
                        icon: Icons.receipt_long_outlined,
                        color: AppColors.expense,
                        isSelected: selectedType == MonthlyPlanType.obligation,
                        onTap: () => setState(() => selectedType = MonthlyPlanType.obligation),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pos',
                      hintText: 'Misal: Makan Harian, Reksadana, Cicilan',
                      prefixIcon: Icon(Icons.label_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: activeColor),
                    decoration: InputDecoration(
                      labelText: 'Anggaran Bulanan (Rp)',
                      prefixText: 'Rp ',
                      prefixStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: activeColor),
                      hintText: '0',
                    ),
                    onChanged: (val) {
                      final formatted = CurrencyFormatter.formatInput(val);
                      if (formatted != val) {
                        amountCtrl.value = TextEditingValue(
                          text: formatted,
                          selection: TextSelection.collapsed(offset: formatted.length),
                        );
                      }
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [100000, 250000, 500000, 1000000].map((nom) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text('+${CurrencyFormatter.format(nom)}'),
                            onPressed: () => addQuickAmount(nom),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 22),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: activeColor,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      final amount = CurrencyFormatter.parse(amountCtrl.text);
                      if (title.isEmpty || amount <= 0) return;

                      final now = DateTime.now().millisecondsSinceEpoch;
                      await ref.read(databaseProvider).insertMonthlyPlan(
                            MonthlyPlansCompanion.insert(
                              id: const Uuid().v4(),
                              title: title,
                              allocationType: selectedType,
                              plannedAmount: amount,
                              realizedAmount: const drift.Value(0),
                              createdAt: now,
                              updatedAt: now,
                            ),
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('Simpan Pos Rencana'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAllocationSelector({
    required String label,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.18) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? color : Colors.white12,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? color : Colors.white54, size: 20),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : Colors.white70,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? color : Colors.white38,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTemplate503020Dialog(BuildContext context, WidgetRef ref, int monthlyIncome) {
    final incomeCtrl = TextEditingController(
      text: monthlyIncome > 0 ? CurrencyFormatter.formatInput(monthlyIncome.toString()) : '',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Template Alokasi 50/30/20'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Otomatis membuat 3 pos rencana bulanan:\n• 50% Uang Bisa Dipakai (Spend)\n• 30% Tanggungan & Kewajiban\n• 20% Tabungan & Investasi',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: incomeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Dana / Gaji Bulanan (Rp)',
                prefixText: 'Rp ',
              ),
              onChanged: (val) {
                final formatted = CurrencyFormatter.formatInput(val);
                if (formatted != val) {
                  incomeCtrl.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              final total = CurrencyFormatter.parse(incomeCtrl.text);
              if (total <= 0) return;

              final db = ref.read(databaseProvider);
              final now = DateTime.now().millisecondsSinceEpoch;
              const uuid = Uuid();

              final spend = (total * 0.5).round();
              final obligation = (total * 0.3).round();
              final invest = total - spend - obligation;

              await db.insertMonthlyPlan(MonthlyPlansCompanion.insert(
                id: uuid.v4(),
                title: 'Kebutuhan & Harian (50%)',
                allocationType: MonthlyPlanType.spend,
                plannedAmount: spend,
                createdAt: now,
                updatedAt: now,
              ));
              await db.insertMonthlyPlan(MonthlyPlansCompanion.insert(
                id: uuid.v4(),
                title: 'Tanggungan & Tagihan (30%)',
                allocationType: MonthlyPlanType.obligation,
                plannedAmount: obligation,
                createdAt: now + 1,
                updatedAt: now + 1,
              ));
              await db.insertMonthlyPlan(MonthlyPlansCompanion.insert(
                id: uuid.v4(),
                title: 'Tabungan & Investasi (20%)',
                allocationType: MonthlyPlanType.savingsInvest,
                plannedAmount: invest,
                createdAt: now + 2,
                updatedAt: now + 2,
              ));

              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
  }

  void _showRealizePlanDialog(
    BuildContext context,
    WidgetRef ref,
    MonthlyPlan plan,
    List<Wallet> wallets,
  ) {
    final amountCtrl = TextEditingController();
    Wallet? selectedWallet = wallets.isNotEmpty ? wallets.first : null;
    bool deductWallet = wallets.isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Container(
          padding: EdgeInsets.only(
            top: 14,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Realisasi: ${plan.title}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Terpakai: ${CurrencyFormatter.format(plan.realizedAmount)} / ${CurrencyFormatter.format(plan.plannedAmount)}',
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.accentEmerald),
                  decoration: const InputDecoration(
                    labelText: 'Nominal Terpakai / Disetor (Rp)',
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  onChanged: (val) {
                    final formatted = CurrencyFormatter.formatInput(val);
                    if (formatted != val) {
                      amountCtrl.value = TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(offset: formatted.length),
                      );
                    }
                  },
                ),
                if (wallets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.accentEmerald,
                    value: deductWallet,
                    onChanged: (v) => setState(() => deductWallet = v),
                    title: const Text('Potong saldo dompet juga', style: TextStyle(fontSize: 13)),
                  ),
                  if (deductWallet)
                    DropdownButtonFormField<Wallet>(
                      value: selectedWallet,
                      decoration: const InputDecoration(labelText: 'Pilih Dompet / Cash'),
                      items: wallets
                          .map((w) => DropdownMenuItem(value: w, child: Text(w.name)))
                          .toList(),
                      onChanged: (val) => setState(() => selectedWallet = val),
                    ),
                ],
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: () async {
                    final amount = CurrencyFormatter.parse(amountCtrl.text);
                    if (amount <= 0) return;

                    await ref.read(databaseProvider).addMonthlyPlanRealization(
                          planId: plan.id,
                          amount: amount,
                          walletId: deductWallet ? selectedWallet?.id : null,
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('Simpan Realisasi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
