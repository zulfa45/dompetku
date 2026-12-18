import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../data/providers.dart';
import '../wallet/widgets/leather_background.dart';

class LockScreen extends ConsumerStatefulWidget {
  final Widget child;

  const LockScreen({super.key, required this.child});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> with WidgetsBindingObserver {
  String _enteredPin = '';
  String? _errorMessage;
  bool _hasAttemptedBiometric = false;
  int _lockoutSeconds = 0;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncLockoutState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkBiometricOnLaunch();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lockoutTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      final lockState = ref.read(appLockProvider);
      if (lockState.isLockEnabled && lockState.isUnlocked) {
        ref.read(appLockProvider.notifier).lock();
        _hasAttemptedBiometric = false;
        if (mounted) {
          setState(() {
            _enteredPin = '';
            _errorMessage = null;
          });
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      _syncLockoutState();
      _checkBiometricOnLaunch();
    }
  }

  void _syncLockoutState() {
    final remaining = ref.read(appLockProvider.notifier).getRemainingLockoutSeconds();
    if (remaining > 0) {
      _startLockoutCountdown(remaining);
    }
  }

  void _startLockoutCountdown(int seconds) {
    _lockoutTimer?.cancel();
    setState(() {
      _lockoutSeconds = seconds;
      _enteredPin = '';
      _errorMessage = 'Terlalu banyak percobaan. Coba lagi dalam $_lockoutSeconds detik.';
    });
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockoutSeconds <= 1) {
        timer.cancel();
        setState(() {
          _lockoutSeconds = 0;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _lockoutSeconds--;
          _errorMessage = 'Terlalu banyak percobaan. Coba lagi dalam $_lockoutSeconds detik.';
        });
      }
    });
  }

  Future<void> _checkBiometricOnLaunch() async {
    final lockState = ref.read(appLockProvider);
    if (lockState.isLockEnabled && !lockState.isUnlocked && lockState.useBiometrics && !_hasAttemptedBiometric) {
      _hasAttemptedBiometric = true;
      await ref.read(appLockProvider.notifier).authenticateWithBiometrics();
    }
  }

  void _onNumberPressed(int number) {
    if (_lockoutSeconds > 0) return;
    HapticFeedback.lightImpact();
    if (_enteredPin.length < 6) {
      setState(() {
        _enteredPin += number.toString();
        _errorMessage = null;
      });

      if (_enteredPin.length >= 4) {
        _tryUnlock();
      }
    }
  }

  void _onBackspace() {
    if (_lockoutSeconds > 0) return;
    HapticFeedback.selectionClick();
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMessage = null;
      });
    }
  }

  Future<void> _tryUnlock() async {
    final notifier = ref.read(appLockProvider.notifier);
    final ok = await notifier.verifyAndUnlockWithPin(_enteredPin);
    if (!mounted) return;
    if (!ok && _enteredPin.length >= 6) {
      HapticFeedback.vibrate();
      final lockoutSecs = await notifier.registerFailedPinAttempt();
      if (!mounted) return;
      if (lockoutSecs > 0) {
        _startLockoutCountdown(lockoutSecs);
      } else {
        setState(() {
          _errorMessage = 'PIN salah. Silakan coba lagi.';
          _enteredPin = '';
        });
      }
    }
  }

  Future<void> _triggerBiometric() async {
    HapticFeedback.lightImpact();
    final ok = await ref.read(appLockProvider.notifier).authenticateWithBiometrics();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Autentikasi biometrik tidak berhasil')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);

    // Jika kunci tidak aktif atau sudah dibuka, tampilkan child (aplikasi)
    if (!lockState.isLockEnabled || lockState.isUnlocked) {
      return widget.child;
    }

    return Scaffold(
      body: LeatherBackground(
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 20),
              // Bagian Atas: Logo Eksklusif & Instruksi
              Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accentGold.withValues(alpha: 0.35),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: const Color(0xFF1E3A8A).withValues(alpha: 0.4),
                          blurRadius: 30,
                          offset: const Offset(0, 8),
                        ),
                      ],
                      border: Border.all(
                        color: AppColors.accentGold.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'DompetKu Vault',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Masukkan PIN lokal Anda untuk membuka dompet',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.lightGold.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Indikator Titik PIN Emas
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (index) {
                      final isFilled = index < _enteredPin.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        width: isFilled ? 16 : 14,
                        height: isFilled ? 16 : 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled ? AppColors.accentGold : Colors.white12,
                          border: Border.all(
                            color: isFilled ? AppColors.lightGold : Colors.white30,
                            width: 1.5,
                          ),
                          boxShadow: isFilled
                              ? [
                                  BoxShadow(
                                    color: AppColors.accentGold.withValues(alpha: 0.5),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      );
                    }),
                  ),

                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),

              // Keypad Angka di Bagian Bawah
              Padding(
                padding: const EdgeInsets.only(left: 36, right: 36, bottom: 24),
                child: Column(
                  children: [
                    _buildKeypadRow([1, 2, 3]),
                    const SizedBox(height: 16),
                    _buildKeypadRow([4, 5, 6]),
                    const SizedBox(height: 16),
                    _buildKeypadRow([7, 8, 9]),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Tombol Biometrik (jika aktif)
                        if (lockState.useBiometrics)
                          _buildActionButton(
                            icon: Icons.fingerprint_rounded,
                            onTap: _triggerBiometric,
                            color: AppColors.accentGold,
                          )
                        else
                          const SizedBox(width: 68, height: 68),

                        // Tombol 0
                        _buildNumberButton(0),

                        // Tombol Hapus (Backspace)
                        _buildActionButton(
                          icon: Icons.backspace_outlined,
                          onTap: _onBackspace,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<int> numbers) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: numbers.map((n) => _buildNumberButton(n)).toList(),
    );
  }

  Widget _buildNumberButton(int number) {
    return InkWell(
      onTap: () => _onNumberPressed(number),
      borderRadius: BorderRadius.circular(36),
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.06),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            number.toString(),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(36),
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.04),
        ),
        child: Center(
          child: Icon(icon, color: color, size: 28),
        ),
      ),
    );
  }
}
