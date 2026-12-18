import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:drift/drift.dart' as drift;
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import 'widgets/leather_background.dart';

class AddEditWalletScreen extends ConsumerStatefulWidget {
  final Wallet? existingWallet;

  const AddEditWalletScreen({super.key, this.existingWallet});

  @override
  ConsumerState<AddEditWalletScreen> createState() => _AddEditWalletScreenState();
}

class _AddEditWalletScreenState extends ConsumerState<AddEditWalletScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _maskedLabelController;
  late TextEditingController _androidPackageController;
  late TextEditingController _deepLinkController;
  late TextEditingController _initialBalanceController;

  late Color _selectedColor;
  bool _isCustom = false;

  bool get isEditing => widget.existingWallet != null;

  @override
  void initState() {
    super.initState();
    final w = widget.existingWallet;
    _nameController = TextEditingController(text: w?.name ?? '');
    _maskedLabelController = TextEditingController(text: w?.maskedLabel ?? '•••• 1234');
    _androidPackageController = TextEditingController(text: w?.androidPackage ?? '');
    _deepLinkController = TextEditingController(text: w?.deepLink ?? '');
    _initialBalanceController = TextEditingController(
      text: w != null ? CurrencyFormatter.formatInput(w.balance.toString()) : '0',
    );

    if (w != null) {
      _selectedColor = _parseColor(w.colorHex);
    } else {
      // Default template awal
      _applyTemplate(DefaultWalletTemplates.templates.first);
    }
  }

  Color _parseColor(String hex) {
    try {
      final buffer = StringBuffer();
      if (hex.length == 6 || hex.length == 7) buffer.write('ff');
      buffer.write(hex.replaceFirst('#', ''));
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return AppColors.dana;
    }
  }

  String _colorToHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
  }

  void _applyTemplate(WalletTemplate t) {
    setState(() {
      _nameController.text = t.name;
      _maskedLabelController.text = t.maskedLabel;
      _androidPackageController.text = t.androidPackage;
      _deepLinkController.text = t.deepLink;
      _selectedColor = _parseColor(t.colorHex);
      _isCustom = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _maskedLabelController.dispose();
    _androidPackageController.dispose();
    _deepLinkController.dispose();
    _initialBalanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Kartu Dompet' : 'Tambah Kartu Dompet'),
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              tooltip: 'Hapus Kartu',
              onPressed: _confirmDeleteWallet,
            ),
        ],
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Template Selector (hanya jika mode tambah baru)
              if (!isEditing) ...[
                const Text(
                  'Pilih Template Cepat',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white70),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...DefaultWalletTemplates.templates.map((tpl) {
                        final isSelected = !_isCustom && _nameController.text == tpl.name;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(tpl.name),
                            selected: isSelected,
                            selectedColor: _parseColor(tpl.colorHex).withValues(alpha: 0.35),
                            avatar: CircleAvatar(
                              backgroundColor: _parseColor(tpl.colorHex),
                              radius: 8,
                            ),
                            onSelected: (_) => _applyTemplate(tpl),
                          ),
                        );
                      }),
                      ChoiceChip(
                        label: const Text('Kustom'),
                        selected: _isCustom,
                        avatar: const Icon(Icons.tune_rounded, size: 16),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _isCustom = true;
                              _nameController.clear();
                              _androidPackageController.clear();
                              _deepLinkController.clear();
                              _maskedLabelController.text = '•••• 9999';
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Pilihan Warna Kartu
              const Text(
                'Warna Kartu',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white70),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: AppColors.customCardPalette.map((color) {
                  final isSelected = _selectedColor.toARGB32() == color.toARGB32();
                  return InkWell(
                    onTap: () => setState(() => _selectedColor = color),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                        boxShadow: [
                          if (isSelected)
                            BoxShadow(
                              color: color.withValues(alpha: 0.6),
                              blurRadius: 8,
                            ),
                        ],
                      ),
                      child: isSelected
                          ? const Icon(Icons.check, color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // Nama Dompet
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nama Dompet / E-Wallet',
                  hintText: 'Misal: DANA, OVO, Bank Jago',
                  prefixIcon: Icon(Icons.credit_card_rounded),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nama dompet wajib diisi';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Nomor Samaran Dekoratif
              TextFormField(
                controller: _maskedLabelController,
                decoration: const InputDecoration(
                  labelText: 'Label Samaran (Dekoratif)',
                  hintText: 'Misal: •••• 4821',
                  prefixIcon: Icon(Icons.pin_outlined),
                  helperText: 'Teks dekoratif nomor kartu ATM (bukan nomor HP/rahasia)',
                ),
              ),

              const SizedBox(height: 16),

              // Paket Aplikasi Android (androidPackage)
              TextFormField(
                controller: _androidPackageController,
                decoration: const InputDecoration(
                  labelText: 'Nama Paket Android (Package Name)',
                  hintText: 'Misal: id.dana, ovo.id, com.gojek.app',
                  prefixIcon: Icon(Icons.android_rounded),
                  helperText: 'Digunakan untuk membuka aplikasi via Android Intent',
                ),
              ),

              const SizedBox(height: 16),

              // Deep Link (Opsional)
              TextFormField(
                controller: _deepLinkController,
                decoration: const InputDecoration(
                  labelText: 'Skema Deep Link (Opsional)',
                  hintText: 'Misal: dana://, ovo://, gojek://',
                  prefixIcon: Icon(Icons.link_rounded),
                  helperText: 'Dicoba terlebih dahulu sebelum Intent package',
                ),
              ),

              if (!isEditing) ...[
                const SizedBox(height: 16),
                // Saldo Awal (hanya saat tambah baru)
                TextFormField(
                  controller: _initialBalanceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Saldo Awal (Rp)',
                    prefixText: 'Rp ',
                    prefixIcon: Icon(Icons.monetization_on_outlined),
                    helperText: 'Saldo awal kartu saat pertama dimasukkan',
                  ),
                  onChanged: (val) {
                    final formatted = CurrencyFormatter.formatInput(val);
                    if (formatted != val) {
                      _initialBalanceController.value = TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(offset: formatted.length),
                      );
                    }
                  },
                ),
              ],

              const SizedBox(height: 36),

              // Tombol Simpan
              ElevatedButton.icon(
                onPressed: _saveWallet,
                icon: const Icon(Icons.save_rounded),
                label: Text(isEditing ? 'Simpan Perubahan' : 'Tambahkan Kartu'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentGold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  Future<void> _saveWallet() async {
    if (!_formKey.currentState!.validate()) return;

    final repo = ref.read(walletRepositoryProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final colorHex = _colorToHex(_selectedColor);

    if (isEditing) {
      final existing = widget.existingWallet!;
      final updated = existing.copyWith(
        name: _nameController.text.trim(),
        colorHex: colorHex,
        maskedLabel: _maskedLabelController.text.trim(),
        androidPackage: drift.Value(_androidPackageController.text.trim().isEmpty ? null : _androidPackageController.text.trim()),
        deepLink: drift.Value(_deepLinkController.text.trim().isEmpty ? null : _deepLinkController.text.trim()),
        updatedAt: now,
      );

      await repo.updateWallet(
        WalletsCompanion(
          id: drift.Value(updated.id),
          name: drift.Value(updated.name),
          colorHex: drift.Value(updated.colorHex),
          maskedLabel: drift.Value(updated.maskedLabel),
          androidPackage: drift.Value(updated.androidPackage),
          deepLink: drift.Value(updated.deepLink),
          balance: drift.Value(updated.balance),
          sortOrder: drift.Value(updated.sortOrder),
          createdAt: drift.Value(updated.createdAt),
          updatedAt: drift.Value(updated.updatedAt),
        ),
      );
    } else {
      const uuid = Uuid();
      final newId = uuid.v4();
      final initialBalance = CurrencyFormatter.parse(_initialBalanceController.text);
      final currentWallets = await repo.getAllWallets();

      await repo.addWallet(
        WalletsCompanion.insert(
          id: newId,
          name: _nameController.text.trim(),
          colorHex: colorHex,
          maskedLabel: _maskedLabelController.text.trim(),
          androidPackage: drift.Value(_androidPackageController.text.trim().isEmpty ? null : _androidPackageController.text.trim()),
          deepLink: drift.Value(_deepLinkController.text.trim().isEmpty ? null : _deepLinkController.text.trim()),
          balance: const drift.Value(0),
          sortOrder: drift.Value(currentWallets.length),
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Jika saldo awal > 0, catat transaksi awal agar saldo terupdate & riwayat audit lengkap sesuai PRD
      if (initialBalance > 0) {
        final txRepo = ref.read(transactionRepositoryProvider);
        await txRepo.recordTransaction(
          walletId: newId,
          type: TransactionType.topUp,
          amount: initialBalance,
          note: 'Saldo awal kartu',
        );
      }
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _confirmDeleteWallet() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 36),
        title: const Text('Hapus Kartu Dompet?'),
        content: Text(
          'Kartu "${widget.existingWallet?.name}" beserta seluruh riwayat transaksinya akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop(); // Tutup dialog
              if (widget.existingWallet != null) {
                await ref.read(walletRepositoryProvider).deleteWallet(widget.existingWallet!.id);
              }
              if (mounted) {
                Navigator.of(context).pop(); // Kembali dari screen form
              }
            },
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
  }
}
