import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';

class AddTransactionDialog extends ConsumerStatefulWidget {
  final Wallet wallet;
  final String? initialType;

  const AddTransactionDialog({
    super.key,
    required this.wallet,
    this.initialType,
  });

  @override
  ConsumerState<AddTransactionDialog> createState() => _AddTransactionDialogState();
}

class _AddTransactionDialogState extends ConsumerState<AddTransactionDialog> {
  late String _selectedType;
  late String _selectedCategory;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType ?? TransactionType.expense;
    _selectedCategory = _selectedType == TransactionType.expense
        ? TransactionCategory.food
        : TransactionCategory.salary;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _addQuickAmount(int val) {
    final current = CurrencyFormatter.parse(_amountController.text);
    final next = current + val;
    final formatted = CurrencyFormatter.formatInput(next.toString());
    _amountController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isExpense = _selectedType == TransactionType.expense;
    final activeColor = isExpense ? AppColors.expense : AppColors.income;

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Baris Judul
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Catat Transaksi',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Text(
                      widget.wallet.name,
                      style: const TextStyle(fontSize: 13, color: Colors.white60),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Segmented Button Tipe Transaksi
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                  icon: Icon(Icons.arrow_upward_rounded, color: AppColors.expense),
                ),
                ButtonSegment(
                  value: TransactionType.topUp,
                  label: Text('Top Up'),
                  icon: Icon(Icons.arrow_downward_rounded, color: AppColors.income),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (set) {
                setState(() {
                  _selectedType = set.first;
                  _selectedCategory = _selectedType == TransactionType.expense
                      ? TransactionCategory.food
                      : TransactionCategory.salary;
                });
              },
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: activeColor.withValues(alpha: 0.2),
                selectedForegroundColor: activeColor,
              ),
            ),

            const SizedBox(height: 20),

            // Input Nominal
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: activeColor,
              ),
              decoration: InputDecoration(
                labelText: 'Nominal Rupiah',
                prefixText: 'Rp ',
                prefixStyle: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: activeColor,
                ),
                hintText: '0',
              ),
              onChanged: (val) {
                final formatted = CurrencyFormatter.formatInput(val);
                if (formatted != val) {
                  _amountController.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() {});
              },
            ),

            const SizedBox(height: 12),

            // Quick Nominal Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [10000, 20000, 50000, 100000, 200000, 500000].map((nominal) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text('+${CurrencyFormatter.format(nominal)}'),
                      labelStyle: const TextStyle(fontSize: 12),
                      backgroundColor: Colors.white.withValues(alpha: 0.06),
                      onPressed: () => _addQuickAmount(nominal),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // Keterangan / Catatan
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Keterangan (Opsional)',
                hintText: 'Misal: Beli makan siang, bayar parkir...',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),

            const SizedBox(height: 12),

            // Pilihan Kategori
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: (isExpense
                      ? TransactionCategory.expenseCategories
                      : TransactionCategory.incomeCategories)
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),

            const SizedBox(height: 12),

            // Tanggal & Waktu
            InkWell(
              onTap: _pickDateTime,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 20, color: Colors.white70),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        DateFormat('EEEE, dd MMM yyyy • HH:mm', 'id_ID').format(_selectedDate),
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                    const Icon(Icons.edit_calendar_rounded, size: 18, color: Colors.white38),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Tombol Simpan
            ElevatedButton.icon(
              onPressed: _saveTransaction,
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('Simpan Transaksi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: activeColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _saveTransaction() async {
    final amount = CurrencyFormatter.parse(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harus lebih dari Rp0')),
      );
      return;
    }

    final repo = ref.read(transactionRepositoryProvider);
    final note = _noteController.text.trim();

    await repo.recordTransaction(
      walletId: widget.wallet.id,
      type: _selectedType,
      amount: amount,
      note: note.isNotEmpty ? note : null,
      category: _selectedCategory,
      timestamp: _selectedDate,
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
