import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants.dart';
import '../../../core/currency_formatter.dart';
import '../../../data/db/app_database.dart';
import '../../../platform/notification_parser.dart';
import '../../../platform/notification_sync_service.dart';

class PendingNotificationDialog extends ConsumerStatefulWidget {
  final ParsedTransaction transaction;
  final List<Wallet> wallets;

  const PendingNotificationDialog({
    super.key,
    required this.transaction,
    required this.wallets,
  });

  @override
  ConsumerState<PendingNotificationDialog> createState() => _PendingNotificationDialogState();
}

class _PendingNotificationDialogState extends ConsumerState<PendingNotificationDialog> {
  late String? _selectedWalletId;
  late String _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedWalletId = widget.transaction.walletId ?? (widget.wallets.isNotEmpty ? widget.wallets.first.id : null);
    _selectedType = widget.transaction.type;
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.transaction;
    final isIncome = _selectedType == TransactionType.topUp;
    final color = isIncome ? AppColors.income : AppColors.expense;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.help_outline_rounded, color: AppColors.accentGold, size: 28),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Konfirmasi Notifikasi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aplikasi mendeteksi transaksi dari notifikasi yang membutuhkan konfirmasi Anda:',
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),
            const SizedBox(height: 12),

            // Cuplikan teks asli notifikasi
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.rawTitle,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tx.rawText,
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Nominal terdeteksi
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Nominal:', style: TextStyle(color: Colors.white70)),
                Text(
                  CurrencyFormatter.format(tx.amount),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Pilihan Dompet
            const Text('Pilih Kartu Dompet:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _selectedWalletId,
              items: widget.wallets.map((w) {
                return DropdownMenuItem(
                  value: w.id,
                  child: Text(w.name),
                );
              }).toList(),
              onChanged: (val) {
                setState(() => _selectedWalletId = val);
              },
            ),

            const SizedBox(height: 16),

            // Pilihan Tipe Transaksi
            const Text('Jenis Transaksi:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(
                  value: TransactionType.topUp,
                  label: Text('Top Up'),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (set) {
                setState(() => _selectedType = set.first);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            ref.read(notificationSyncServiceProvider).rejectAmbiguousTransaction(tx);
            Navigator.of(context).pop();
          },
          child: const Text('Abaikan', style: TextStyle(color: Colors.white60)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accentGold,
            foregroundColor: Colors.black,
          ),
          onPressed: _selectedWalletId == null
              ? null
              : () async {
                  await ref.read(notificationSyncServiceProvider).approveAmbiguousTransaction(
                        ParsedTransaction(
                          status: NotificationParseStatus.parsed,
                          walletId: _selectedWalletId,
                          type: _selectedType,
                          amount: tx.amount,
                          note: tx.note,
                          rawTitle: tx.rawTitle,
                          rawText: tx.rawText,
                          timestamp: tx.timestamp,
                        ),
                        _selectedWalletId!,
                      );
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
          child: const Text('Setujui & Perbarui Saldo'),
        ),
      ],
    );
  }
}
