import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';

class TransferDialog extends ConsumerStatefulWidget {
  final List<Wallet> wallets;
  final Wallet? initialFromWallet;

  const TransferDialog({
    super.key,
    required this.wallets,
    this.initialFromWallet,
  });

  @override
  ConsumerState<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<TransferDialog> {
  late Wallet _fromWallet;
  late Wallet _toWallet;
  final _amountController = TextEditingController();
  final _feeController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fromWallet = widget.initialFromWallet ?? widget.wallets.first;
    _toWallet = widget.wallets.firstWhere(
      (w) => w.id != _fromWallet.id,
      orElse: () => widget.wallets.first,
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _feeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _swapWallets() {
    HapticFeedback.selectionClick();
    setState(() {
      final temp = _fromWallet;
      _fromWallet = _toWallet;
      _toWallet = temp;
    });
  }

  @override
  Widget build(BuildContext context) {
    final amount = CurrencyFormatter.parse(_amountController.text);
    final adminFee = CurrencyFormatter.parse(_feeController.text);
    final totalDeducted = amount + adminFee;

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
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Transfer Antar Dompet',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Text(
                      'Pindah saldo E-Wallet atau tarik ke Uang Cash',
                      style: TextStyle(fontSize: 12, color: Colors.white60),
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

            // Dompet Asal & Tujuan + Tombol Tukar
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<Wallet>(
                    value: _fromWallet,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Dari Dompet'),
                    items: widget.wallets
                        .map((w) => DropdownMenuItem(
                              value: w,
                              child: Text(w.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _fromWallet = val;
                          if (_toWallet.id == val.id && widget.wallets.length > 1) {
                            _toWallet = widget.wallets.firstWhere((w) => w.id != val.id);
                          }
                        });
                      }
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: IconButton.filledTonal(
                    tooltip: 'Tukar Asal & Tujuan',
                    onPressed: _swapWallets,
                    icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.accentEmerald),
                  ),
                ),
                Expanded(
                  child: DropdownButtonFormField<Wallet>(
                    value: _toWallet,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ke Dompet'),
                    items: widget.wallets
                        .map((w) => DropdownMenuItem(
                              value: w,
                              child: Text(w.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _toWallet = val);
                      }
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            Text(
              'Saldo ${_fromWallet.name}: ${CurrencyFormatter.format(_fromWallet.balance)}',
              style: const TextStyle(fontSize: 12, color: AppColors.lightGold),
            ),

            const SizedBox(height: 14),

            // Nominal Transfer
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.accentEmerald),
              decoration: const InputDecoration(
                labelText: 'Nominal Transfer',
                prefixText: 'Rp ',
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

            // Biaya Admin (Opsional)
            TextFormField(
              controller: _feeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Biaya Admin (Opsional)',
                prefixText: 'Rp ',
                hintText: '0',
                prefixIcon: Icon(Icons.receipt_outlined),
              ),
              onChanged: (val) {
                final formatted = CurrencyFormatter.formatInput(val);
                if (formatted != val) {
                  _feeController.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() {});
              },
            ),

            const SizedBox(height: 12),

            // Catatan
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Catatan (Opsional)',
                hintText: 'Misal: Tarik tunai ATM / Top up dari DANA',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),

            if (amount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.accentEmerald.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total dipotong dari ${_fromWallet.name}:',
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    Text(
                      CurrencyFormatter.format(totalDeducted),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _submitTransfer,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Proses Transfer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitTransfer() async {
    final amount = CurrencyFormatter.parse(_amountController.text);
    final adminFee = CurrencyFormatter.parse(_feeController.text);

    if (_fromWallet.id == _toWallet.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dompet asal dan tujuan harus berbeda')),
      );
      return;
    }
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal transfer harus lebih dari Rp0')),
      );
      return;
    }

    await ref.read(transactionRepositoryProvider).transferBetweenWallets(
          fromWalletId: _fromWallet.id,
          toWalletId: _toWallet.id,
          amount: amount,
          adminFee: adminFee,
          note: _noteController.text.trim(),
        );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transfer ${CurrencyFormatter.format(amount)} dari ${_fromWallet.name} ke ${_toWallet.name} berhasil!',
          ),
        ),
      );
    }
  }
}
