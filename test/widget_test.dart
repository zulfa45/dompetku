import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/features/wallet/widgets/wallet_card_widget.dart';
import 'package:dompetku/features/splash/splash_screen.dart';

void main() {
  testWidgets('WalletCardWidget menampilkan nama dompet dan saldo berformat Rupiah', (WidgetTester tester) async {
    final sampleWallet = Wallet(
      id: 'wallet-1',
      name: 'DANA',
      colorHex: '#108EE9',
      maskedLabel: '•••• 1089',
      androidPackage: 'id.dana',
      deepLink: 'dana://',
      balance: 150000,
      sortOrder: 0,
      createdAt: 1000,
      updatedAt: 1000,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardWidget(
            wallet: sampleWallet,
            isHidden: false,
          ),
        ),
      ),
    );

    // Verifikasi nama dan saldo muncul
    expect(find.text('DANA'), findsOneWidget);
    expect(find.text('Rp150.000'), findsOneWidget);
    expect(find.text('•••• 1089'), findsOneWidget);
  });

  testWidgets('WalletCardWidget menyembunyikan saldo saat isHidden bernilai true', (WidgetTester tester) async {
    final sampleWallet = Wallet(
      id: 'wallet-2',
      name: 'OVO',
      colorHex: '#4C3494',
      maskedLabel: '•••• 0812',
      androidPackage: 'ovo.id',
      deepLink: 'ovo://',
      balance: 250000,
      sortOrder: 1,
      createdAt: 1000,
      updatedAt: 1000,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardWidget(
            wallet: sampleWallet,
            isHidden: true,
          ),
        ),
      ),
    );

    // Saldo harus disamarkan dengan titik-titik
    expect(find.text('OVO'), findsOneWidget);
    expect(find.text('••••••••'), findsOneWidget);
    expect(find.text('Rp250.000'), findsNothing);
  });

  testWidgets('SplashScreen menampilkan teks DOMPETKU dan subtitle eksklusif', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const MaterialApp(
          home: SplashScreen(),
        ),
      ),
    );

    // Pastikan teks brand eksklusif ter-render
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('DOMPETKU'), findsOneWidget);
    expect(find.text('EXCLUSIVE E-WALLET ORGANIZER'), findsOneWidget);

    // Tunggu timer splash selesai
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump(const Duration(milliseconds: 800));
  });
}
