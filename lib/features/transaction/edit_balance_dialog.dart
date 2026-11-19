import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';

class EditBalanceDialog extends ConsumerStatefulWidget {
  final Wallet wallet;

  const EditBalanceDialog({super.key, required this.wallet});

  @override
  ConsumerState<EditBalanceDialog> createState() => _EditBalanceDialogState();
}

class _EditBalanceDialogState extends ConsumerState<EditBalanceDialog> {
  late TextEditingController _targetBalanceController;
  final _noteController = TextEditingController(text: 'Penyesuaian saldo manual');

  @override
  void initState() {
    super.initState();
    _targetBalanceController = TextEditingController(
      text: CurrencyFormatter.formatInput(widget.wallet.balance.toString()),
    );
  }

  @override
  void dispose() {
    _targetBalanceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentBalance = widget.wallet.balance;
    final targetBalance = CurrencyFormatter.parse(_targetBalanceController.text);
    final diff = targetBalance - currentBalance;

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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Koreksi Saldo Langsung',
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

            // Info Saldo Saat Ini
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Saldo Tercatat:', style: TextStyle(color: Colors.white70)),
                  Text(
                    CurrencyFormatter.format(currentBalance),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Input Saldo Baru
            TextFormField(
              controller: _targetBalanceController,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'Saldo Riil Saat Ini (Rp)',
                prefixText: 'Rp ',
                hintText: '0',
                helperText: 'Isi nominal saldo riil yang ada di aplikasi e-wallet Anda',
              ),
              onChanged: (val) {
                final formatted = CurrencyFormatter.formatInput(val);
                if (formatted != val) {
                  _targetBalanceController.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() {});
              },
            ),

            const SizedBox(height: 12),

            // Selisih Kalkulasi (Audit Trail Preview)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: (diff == 0)
                    ? Colors.white.withValues(alpha: 0.04)
                    : (diff > 0 ? AppColors.income : AppColors.expense).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (diff == 0)
                      ? Colors.transparent
                      : (diff > 0 ? AppColors.income : AppColors.expense).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Selisih (Penyesuaian):', style: TextStyle(fontSize: 13, color: Colors.white70)),
                  Text(
                    CurrencyFormatter.format(diff, showSign: true),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: diff == 0
                          ? Colors.white70
                          : (diff > 0 ? AppColors.income : AppColors.expense),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Catatan
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Catatan Penyesuaian',
                hintText: 'Misal: Koreksi saldo setelah cek aplikasi',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),

            const SizedBox(height: 24),

            // Tombol Simpan Penyesuaian
            ElevatedButton.icon(
              onPressed: _saveAdjustment,
              icon: const Icon(Icons.sync_alt_rounded),
              label: const Text('Simpan Penyesuaian'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adjustment,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAdjustment() async {
    final targetBalance = CurrencyFormatter.parse(_targetBalanceController.text);
    final repo = ref.read(transactionRepositoryProvider);

    await repo.adjustBalance(
      walletId: widget.wallet.id,
      targetBalance: targetBalance,
      note: _noteController.text.trim(),
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
