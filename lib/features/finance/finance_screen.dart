import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../transaction/add_transaction_dialog.dart';
import '../wallet/widgets/leather_background.dart';

class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(financialSnapshotProvider);
    final isHidden = ref.watch(hideBalanceProvider);
    final wallets = snapshot.wallets;

    final sortedCategories = snapshot.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Keuangan'),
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
            children: [
              // 1. KARTU ARUS KAS BULAN INI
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

  Widget _buildCashflowCard(dynamic snapshot, bool isHidden) {
    final net = snapshot.netCashflow as int;
    final netColor = net >= 0 ? AppColors.income : AppColors.expense;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E2B45), AppColors.surface, Color(0xFF0A0F1D)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.45)),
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

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Pos Rencana Bulanan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: const InputDecoration(labelText: 'Jenis Alokasi'),
                  items: const [
                    DropdownMenuItem(value: MonthlyPlanType.spend, child: Text('Uang Bisa Dipakai (Spend)')),
                    DropdownMenuItem(value: MonthlyPlanType.savingsInvest, child: Text('Tabungan & Investasi')),
                    DropdownMenuItem(value: MonthlyPlanType.obligation, child: Text('Tanggungan & Kewajiban')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => selectedType = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Pos',
                    hintText: 'Misal: Makan Harian, Reksadana, Cicilan',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Anggaran Bulanan (Rp)',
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
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            ElevatedButton(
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
              child: const Text('Simpan'),
            ),
          ],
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

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Realisasi: ${plan.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal Terpakai / Disetor (Rp)',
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
              if (wallets.isNotEmpty) ...[
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: deductWallet,
                  onChanged: (v) => setState(() => deductWallet = v ?? false),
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
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            ElevatedButton(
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
