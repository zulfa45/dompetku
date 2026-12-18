import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../data/providers.dart';
import '../../platform/notifications.dart';
import '../../platform/notification_parser.dart';
import '../../platform/notification_sync_service.dart';
import '../wallet/widgets/leather_background.dart';
import 'set_pin_dialog.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> with WidgetsBindingObserver {
  bool _isNotificationPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
    }
  }

  Future<void> _checkPermission() async {
    final granted = await NotificationService().isPermissionGranted();
    if (mounted) {
      setState(() {
        _isNotificationPermissionGranted = granted;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);
    final lockNotifier = ref.read(appLockProvider.notifier);
    final isHidden = ref.watch(hideBalanceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // SEKSI KEAMANAN
              _buildSectionHeader('KEAMANAN & KUNCI APLIKASI'),
              Card(
                color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.security_rounded, color: AppColors.accentGold),
                      title: const Text('Kunci Aplikasi', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Minta PIN / Biometrik saat membuka aplikasi'),
                      activeColor: AppColors.accentGold,
                      value: lockState.isLockEnabled,
                      onChanged: (val) async {
                        HapticFeedback.lightImpact();
                        if (val && !lockState.hasPinConfigured) {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (_) => const SetPinDialog(),
                          );
                          if (ok != true) return;
                        } else {
                          await lockNotifier.setLockEnabled(val);
                        }
                      },
                    ),
                    if (lockState.isLockEnabled) ...[
                      const Divider(height: 1, indent: 56, color: Colors.white10),
                      ListTile(
                        leading: const Icon(Icons.password_rounded, color: AppColors.lightGold),
                        title: const Text('Ubah PIN Lokal'),
                        subtitle: const Text('Atur ulang kombinasi PIN keamanan Anda'),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white60),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          showDialog(
                            context: context,
                            builder: (_) => const SetPinDialog(),
                          );
                        },
                      ),
                      const Divider(height: 1, indent: 56, color: Colors.white10),
                      SwitchListTile(
                        secondary: const Icon(Icons.fingerprint_rounded, color: AppColors.lightGold),
                        title: const Text('Gunakan Biometrik'),
                        subtitle: const Text('Sidik jari atau pemindai wajah perangkat'),
                        activeColor: AppColors.accentGold,
                        value: lockState.useBiometrics,
                        onChanged: (val) async {
                          HapticFeedback.lightImpact();
                          await lockNotifier.setBiometricsEnabled(val);
                        },
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // SEKSI TAMPILAN & PRIVASI
              _buildSectionHeader('TAMPILAN & PRIVASI'),
              Card(
                color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                child: SwitchListTile(
                  secondary: const Icon(Icons.visibility_off_outlined, color: AppColors.accentGold),
                  title: const Text('Sembunyikan Saldo Default', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Otomatis tampilkan saldo sebagai titik-titik (••••)'),
                  activeColor: AppColors.accentGold,
                  value: isHidden,
                  onChanged: (_) {
                    HapticFeedback.lightImpact();
                    ref.read(hideBalanceProvider.notifier).toggle();
                  },
                ),
              ),

              const SizedBox(height: 20),

              // SEKSI OTOMATISASI NOTIFIKASI (FASE 2)
              _buildSectionHeader('OTOMATISASI NOTIFIKASI TRANSAKSI'),
              Card(
                color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.notifications_active_outlined, color: AppColors.accentGold, size: 24),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Akses Notifikasi Android',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (_isNotificationPermissionGranted ? AppColors.income : Colors.orangeAccent).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: (_isNotificationPermissionGranted ? AppColors.income : Colors.orangeAccent).withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              _isNotificationPermissionGranted ? 'AKTIF' : 'BELUM DIIZINKAN',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: _isNotificationPermissionGranted ? AppColors.income : Colors.orangeAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Dengan izin ini, DompetKu membaca notifikasi top up & pembayaran dari DANA, OVO, GoPay, dan ShopeePay untuk mengupdate saldo kartu secara otomatis tanpa pernah login ke akun Anda.',
                        style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          await NotificationService().requestPermission();
                          await _checkPermission();
                        },
                        icon: const Icon(Icons.settings_applications_rounded, size: 18),
                        label: Text(_isNotificationPermissionGranted ? 'Kelola Izin Notifikasi' : 'Buka Pengaturan Akses Notifikasi'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isNotificationPermissionGranted ? Colors.white12 : AppColors.accentGold,
                          foregroundColor: _isNotificationPermissionGranted ? Colors.white : Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _showSimulationDialog,
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text('Uji Coba Simulasi Notifikasi'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // SEKSI TENTANG APLIKASI & RESET
              _buildSectionHeader('TENTANG DOMPETKU'),
              Card(
                color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
                        ),
                      ),
                      title: const Text('100% Pribadi & Offline', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: const Text(
                        'Tidak ada server luar, tidak meminta nomor HP/PIN/OTP e-wallet, dan tidak menarik saldo dari server bank.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const Divider(height: 1, indent: 56, color: Colors.white10),
                    ListTile(
                      leading: const Icon(Icons.restart_alt_rounded, color: Colors.orangeAccent),
                      title: const Text('Reset Template Bawaan'),
                      subtitle: const Text('Tambahkan kembali DANA, OVO, GoPay, dan ShopeePay jika terhapus'),
                      onTap: () => _confirmResetTemplates(context, ref),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
              Center(
                child: Column(
                  children: [
                    Text(
                      'DOMPETKU EXCLUSIVE v1.0.0',
                      style: TextStyle(
                        color: AppColors.lightGold.withValues(alpha: 0.6),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Auto-Sync & Offline Encrypted Storage',
                      style: TextStyle(color: Colors.white30, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.lightGold.withValues(alpha: 0.7),
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  void _showSimulationDialog() {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uji Simulasi Notifikasi'),
        content: const Text(
          'Pilih jenis notifikasi uji coba untuk melihat bagaimana saldo kartu langsung diperbarui secara otomatis:',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.income,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final wallets = await ref.read(walletRepositoryProvider).getAllWallets();
              if (wallets.isEmpty) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tambahkan minimal 1 kartu dompet terlebih dahulu.')),
                  );
                }
                return;
              }
              // Simulasikan notifikasi Top Up DANA Rp50.000
              final syncService = ref.read(notificationSyncServiceProvider);
              await syncService.approveAmbiguousTransaction(
                ParsedTransaction(
                  status: NotificationParseStatus.parsed,
                  type: TransactionType.topUp,
                  amount: 50000,
                  note: 'Simulasi Top Up DANA Rp50.000',
                  rawTitle: 'Top Up Berhasil',
                  rawText: 'Saldo DANA Anda bertambah Rp50.000',
                  timestamp: DateTime.now(),
                ),
                wallets.first.id,
              );
            },
            child: const Text('Uji Top Up (+Rp50rb)'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final wallets = await ref.read(walletRepositoryProvider).getAllWallets();
              if (wallets.isEmpty) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tambahkan minimal 1 kartu dompet terlebih dahulu.')),
                  );
                }
                return;
              }
              // Simulasikan notifikasi Pembayaran Rp25.000
              final syncService = ref.read(notificationSyncServiceProvider);
              await syncService.approveAmbiguousTransaction(
                ParsedTransaction(
                  status: NotificationParseStatus.parsed,
                  type: TransactionType.expense,
                  amount: 25000,
                  note: 'Simulasi Pembayaran Rp25.000',
                  rawTitle: 'Pembayaran Berhasil',
                  rawText: 'Anda telah membayar Rp25.000',
                  timestamp: DateTime.now(),
                ),
                wallets.first.id,
              );
            },
            child: const Text('Uji Bayar (-Rp25rb)'),
          ),
        ],
      ),
    );
  }

  void _confirmResetTemplates(BuildContext context, WidgetRef ref) {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Template Bawaan?'),
        content: const Text(
          'Aplikasi akan memastikan 4 kartu e-wallet bawaan (DANA, OVO, GoPay, ShopeePay) tersedia di dompet Anda. Kartu yang sudah ada tidak akan hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGold,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(databaseProvider).restoreMissingDefaultWallets();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Template bawaan berhasil diperbarui.')),
                );
              }
            },
            child: const Text('Reset Template'),
          ),
        ],
      ),
    );
  }
}
