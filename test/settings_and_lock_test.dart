import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/data/repositories/settings_repository.dart';

class _FakeLocalAuthentication implements LocalAuthentication {
  bool canCheckResult;
  bool deviceSupportedResult;
  bool authenticateResult;
  bool shouldThrow;

  _FakeLocalAuthentication({
    this.canCheckResult = true,
    this.deviceSupportedResult = true,
    this.authenticateResult = true,
    this.shouldThrow = false,
  });

  @override
  Future<bool> get canCheckBiometrics async => canCheckResult;

  @override
  Future<bool> isDeviceSupported() async => deviceSupportedResult;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #authenticate) {
      if (shouldThrow) {
        return Future<bool>.error(Exception('Sensor biometrik bermasalah'));
      }
      return Future<bool>.value(authenticateResult);
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsRepository Tests', () {
    late SettingsRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      repo = SettingsRepository(prefs, const FlutterSecureStorage());
    });

    test('Nilai default awal sesuai ekspektasi aplikasi', () async {
      expect(repo.getHideBalance(), false);
      expect(repo.isLockEnabled(), false);
      expect(repo.isBiometricEnabled(), false);
      expect(repo.getFailedPinAttempts(), 0);
      expect(repo.getPinLockoutUntil(), isNull);
      expect(repo.isAiNotifValidationEnabled(), true);
      expect(await repo.getPinHash(), isNull);
      expect(await repo.getGeminiApiKey(), isNull);
    });

    test('Menyimpan, memverifikasi, dan menghapus PIN pada secure storage', () async {
      await repo.setPin('246810');
      final storedHash = await repo.getPinHash();
      expect(storedHash, isNotNull);
      expect(storedHash, isNot('246810'));
      expect(await repo.verifyPin('246810'), true);
      expect(await repo.verifyPin('111111'), false);

      await repo.removePin();
      expect(await repo.getPinHash(), isNull);
      expect(await repo.verifyPin('246810'), false);
    });

    test('Menyimpan preferensi privasi, lockout, AI validation, dan Gemini API key', () async {
      await repo.setHideBalance(true);
      await repo.setLockEnabled(true);
      await repo.setBiometricEnabled(true);
      await repo.setFailedPinAttempts(3);
      await repo.setPinLockoutUntil(1893456000000);
      await repo.setAiNotifValidationEnabled(false);
      await repo.setGeminiApiKey('  AIzaSampleKey123  ');

      expect(repo.getHideBalance(), true);
      expect(repo.isLockEnabled(), true);
      expect(repo.isBiometricEnabled(), true);
      expect(repo.getFailedPinAttempts(), 3);
      expect(repo.getPinLockoutUntil(), 1893456000000);
      expect(repo.isAiNotifValidationEnabled(), false);
      expect(await repo.getGeminiApiKey(), 'AIzaSampleKey123');

      await repo.setPinLockoutUntil(null);
      await repo.setGeminiApiKey('   ');
      expect(repo.getPinLockoutUntil(), isNull);
      expect(await repo.getGeminiApiKey(), isNull);
    });
  });

  group('HideBalanceNotifier Tests', () {
    test('Membaca status awal dan melakukan toggle dengan persistensi', () async {
      SharedPreferences.setMockInitialValues({'hide_balance': true});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SettingsRepository(prefs, const FlutterSecureStorage());

      final notifier = HideBalanceNotifier(repo);
      expect(notifier.state, true);

      await notifier.toggle();
      expect(notifier.state, false);
      expect(repo.getHideBalance(), false);

      await notifier.toggle();
      expect(notifier.state, true);
      expect(repo.getHideBalance(), true);
    });
  });

  group('AppLockNotifier Tests', () {
    Future<(SettingsRepository, _FakeLocalAuthentication, AppLockNotifier)> createLockHarness({
      Map<String, Object> initialPrefs = const {},
      bool canCheck = true,
      bool deviceSupported = true,
      bool authResult = true,
      bool authThrows = false,
      String? initialPin,
    }) async {
      SharedPreferences.setMockInitialValues(initialPrefs);
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SettingsRepository(prefs, const FlutterSecureStorage());
      if (initialPin != null) {
        await repo.setPin(initialPin);
      }
      final auth = _FakeLocalAuthentication(
        canCheckResult: canCheck,
        deviceSupportedResult: deviceSupported,
        authenticateResult: authResult,
        shouldThrow: authThrows,
      );
      final notifier = AppLockNotifier(repo, auth);
      await Future<void>.delayed(Duration.zero);
      return (repo, auth, notifier);
    }

    test('Status awal terbuka saat lock nonaktif dan terkunci saat lock aktif', () async {
      final (_, _, unlockedNotifier) = await createLockHarness();
      expect(unlockedNotifier.state.isLockEnabled, false);
      expect(unlockedNotifier.state.isUnlocked, true);
      expect(unlockedNotifier.state.hasPinConfigured, false);

      final (_, _, lockedNotifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true},
        initialPin: '123456',
      );
      expect(lockedNotifier.state.isLockEnabled, true);
      expect(lockedNotifier.state.isUnlocked, false);
      expect(lockedNotifier.state.hasPinConfigured, true);
    });

    test('Verifikasi PIN membuka kunci, mereset percobaan gagal, dan lock mengunci kembali', () async {
      final (repo, _, notifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true, 'failed_pin_attempts': 2},
        initialPin: '123456',
      );

      expect(await notifier.verifyAndUnlockWithPin('000000'), false);
      expect(notifier.state.isUnlocked, false);

      expect(await notifier.verifyAndUnlockWithPin('123456'), true);
      expect(notifier.state.isUnlocked, true);
      expect(repo.getFailedPinAttempts(), 0);
      expect(repo.getPinLockoutUntil(), isNull);

      notifier.lock();
      expect(notifier.state.isUnlocked, false);
    });

    test('Lockout 30 detik aktif setelah 5 kali PIN salah dan memblokir verifikasi', () async {
      final (repo, _, notifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true},
        initialPin: '123456',
      );

      for (int i = 0; i < 4; i++) {
        final secs = await notifier.registerFailedPinAttempt();
        expect(secs, 0);
      }
      expect(repo.getFailedPinAttempts(), 4);

      final lockoutSecs = await notifier.registerFailedPinAttempt();
      expect(lockoutSecs, 30);
      expect(repo.getFailedPinAttempts(), 0);
      expect(notifier.getRemainingLockoutSeconds(), inInclusiveRange(1, 30));

      // Meski PIN benar, verifikasi tetap ditolak selama masa lockout aktif
      expect(await notifier.verifyAndUnlockWithPin('123456'), false);
      expect(notifier.state.isUnlocked, false);
    });

    test('Autentikasi biometrik berhasil, gagal jika perangkat tidak mendukung, dan aman saat error', () async {
      final (_, _, okNotifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true, 'use_biometrics': true},
        authResult: true,
      );
      expect(await okNotifier.authenticateWithBiometrics(), true);
      expect(okNotifier.state.isUnlocked, true);

      final (_, _, unsupportedNotifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true},
        canCheck: false,
        deviceSupported: false,
      );
      expect(await unsupportedNotifier.authenticateWithBiometrics(), false);
      expect(unsupportedNotifier.state.isUnlocked, false);

      final (_, _, errorNotifier) = await createLockHarness(
        initialPrefs: {'is_lock_enabled': true},
        authThrows: true,
      );
      expect(await errorNotifier.authenticateWithBiometrics(), false);
      expect(errorNotifier.state.isUnlocked, false);
    });

    test('lock() tidak mengubah status ketika kunci aplikasi nonaktif', () async {
      final (_, _, notifier) = await createLockHarness();
      expect(notifier.state.isUnlocked, true);
      notifier.lock();
      expect(notifier.state.isUnlocked, true);

      await notifier.setPin('9988');
      expect(notifier.state.hasPinConfigured, true);

      await notifier.setBiometricsEnabled(true);
      expect(notifier.state.useBiometrics, true);

      await notifier.setLockEnabled(true);
      await notifier.setLockEnabled(false);
      expect(notifier.state.isUnlocked, true);
    });
  });
}
