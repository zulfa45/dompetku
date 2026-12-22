import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/features/wallet/widgets/pocket_card_holder.dart';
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
    await initializeDateFormatting('id_ID', null);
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

  testWidgets('PocketCardHolder menampilkan total saldo dan merespons klik kartu', (WidgetTester tester) async {
    bool tapped = false;
    final wallets = [
      Wallet(
        id: 'w-1',
        name: 'DANA',
        colorHex: '#108EE9',
        maskedLabel: '•••• 1089',
        androidPackage: 'id.dana',
        deepLink: 'dana://',
        balance: 250000,
        sortOrder: 0,
        createdAt: 1000,
        updatedAt: 1000,
      ),
      Wallet(
        id: 'w-2',
        name: 'Uang Cash',
        colorHex: '#059669',
        maskedLabel: 'TUNAI • IDR',
        androidPackage: null,
        deepLink: null,
        balance: 100000,
        sortOrder: 1,
        createdAt: 1000,
        updatedAt: 1000,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PocketCardHolder(
            wallets: wallets,
            totalBalance: 350000,
            isHidden: false,
            onToggleHide: () {},
            onTapPocket: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Saldo Total'), findsOneWidget);
    expect(find.text('Rp350.000'), findsOneWidget);
    expect(find.text('2 Kartu • Ketuk'), findsOneWidget);

    await tester.tap(find.byType(PocketCardHolder));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tapped, true);
  });

  testWidgets('WalletCardWidget menampilkan desain uang kertas untuk Uang Cash', (WidgetTester tester) async {
    final cashWallet = Wallet(
      id: 'w-cash',
      name: 'Uang Cash',
      colorHex: '#059669',
      maskedLabel: 'TUNAI • IDR',
      androidPackage: null,
      deepLink: null,
      balance: 500000,
      sortOrder: 4,
      createdAt: 1000,
      updatedAt: 1000,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardWidget(wallet: cashWallet),
        ),
      ),
    );

    expect(find.text('UANG CASH'), findsOneWidget);
    expect(find.text('UANG TUNAI'), findsOneWidget);
    expect(find.text('Rp500.000'), findsOneWidget);
    expect(find.byIcon(Icons.payments_rounded), findsOneWidget);
  });
}
