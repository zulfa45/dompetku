import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'db/app_database.dart';
import 'repositories/settings_repository.dart';
import 'repositories/transaction_repository.dart';
import 'repositories/wallet_repository.dart';

// --- BASIS PROVIDERS ---

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be initialized before runApp');
});

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

final localAuthProvider = Provider<LocalAuthentication>((ref) {
  return LocalAuthentication();
});

// --- REPOSITORIES ---

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return WalletRepository(db);
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return TransactionRepository(db);
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final secureStorage = ref.watch(secureStorageProvider);
  return SettingsRepository(prefs, secureStorage);
});

// --- DATA STREAMS ---

final walletsStreamProvider = StreamProvider<List<Wallet>>((ref) {
  final repo = ref.watch(walletRepositoryProvider);
  return repo.watchAllWallets();
});

final walletDetailStreamProvider = StreamProvider.family<Wallet?, String>((ref, id) {
  final repo = ref.watch(walletRepositoryProvider);
  return repo.watchWalletById(id);
});

final walletTransactionsStreamProvider = StreamProvider.family<List<Transaction>, String>((ref, walletId) {
  final repo = ref.watch(transactionRepositoryProvider);
  return repo.watchTransactionsForWallet(walletId);
});

final allTransactionsStreamProvider = StreamProvider<List<Transaction>>((ref) {
  final repo = ref.watch(transactionRepositoryProvider);
  return repo.watchAllTransactions();
});

// --- TOTAL SALDO PROVIDER ---

final totalBalanceProvider = Provider<int>((ref) {
  final walletsAsync = ref.watch(walletsStreamProvider);
  return walletsAsync.maybeWhen(
    data: (wallets) => wallets.fold<int>(0, (sum, w) => sum + w.balance),
    orElse: () => 0,
  );
});

// --- HIDE BALANCE NOTIFIER ---

class HideBalanceNotifier extends StateNotifier<bool> {
  final SettingsRepository _repo;

  HideBalanceNotifier(this._repo) : super(_repo.getHideBalance());

  Future<void> toggle() async {
    final next = !state;
    state = next;
    await _repo.setHideBalance(next);
  }
}

final hideBalanceProvider = StateNotifierProvider<HideBalanceNotifier, bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return HideBalanceNotifier(repo);
});

// --- APP LOCK & AUTH NOTIFIER ---

class AppLockState {
  final bool isLockEnabled;
  final bool useBiometrics;
  final bool isUnlocked;
  final bool hasPinConfigured;

  const AppLockState({
    required this.isLockEnabled,
    required this.useBiometrics,
    required this.isUnlocked,
    required this.hasPinConfigured,
  });

  AppLockState copyWith({
    bool? isLockEnabled,
    bool? useBiometrics,
    bool? isUnlocked,
    bool? hasPinConfigured,
  }) {
    return AppLockState(
      isLockEnabled: isLockEnabled ?? this.isLockEnabled,
      useBiometrics: useBiometrics ?? this.useBiometrics,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      hasPinConfigured: hasPinConfigured ?? this.hasPinConfigured,
    );
  }
}

class AppLockNotifier extends StateNotifier<AppLockState> {
  final SettingsRepository _repo;
  final LocalAuthentication _localAuth;

  AppLockNotifier(this._repo, this._localAuth)
      : super(
          AppLockState(
            isLockEnabled: _repo.isLockEnabled(),
            useBiometrics: _repo.isBiometricEnabled(),
            isUnlocked: !_repo.isLockEnabled(), // Jika tidak dikunci, otomatis terbuka
            hasPinConfigured: false,
          ),
        ) {
    _checkInitialPinStatus();
  }

  Future<void> _checkInitialPinStatus() async {
    final pinHash = await _repo.getPinHash();
    state = state.copyWith(
      hasPinConfigured: pinHash != null && pinHash.isNotEmpty,
      isUnlocked: !state.isLockEnabled,
    );
  }

  Future<void> setLockEnabled(bool enabled) async {
    await _repo.setLockEnabled(enabled);
    state = state.copyWith(
      isLockEnabled: enabled,
      isUnlocked: !enabled ? true : state.isUnlocked,
    );
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    await _repo.setBiometricEnabled(enabled);
    state = state.copyWith(useBiometrics: enabled);
  }

  Future<void> setPin(String pin) async {
    await _repo.setPin(pin);
    state = state.copyWith(hasPinConfigured: true);
  }

  Future<bool> verifyAndUnlockWithPin(String pin) async {
    final ok = await _repo.verifyPin(pin);
    if (ok) {
      state = state.copyWith(isUnlocked: true);
    }
    return ok;
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
      if (!canCheck) return false;

      final success = await _localAuth.authenticate(
        localizedReason: 'Buka kunci DompetKu untuk melihat saldo Anda',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      if (success) {
        state = state.copyWith(isUnlocked: true);
      }
      return success;
    } catch (e) {
      return false;
    }
  }

  void lock() {
    if (state.isLockEnabled) {
      state = state.copyWith(isUnlocked: false);
    }
  }
}

final appLockProvider = StateNotifierProvider<AppLockNotifier, AppLockState>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  final localAuth = ref.watch(localAuthProvider);
  return AppLockNotifier(repo, localAuth);
});
