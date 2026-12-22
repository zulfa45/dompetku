import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/core/constants.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/data/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Riverpod Financial & Total Balance Providers Tests', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      db = AppDatabase(NativeDatabase.memory());
      await db.seedDefaultWallets();

      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(db),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test('totalBalanceProvider menjumlahkan saldo seluruh dompet secara reaktif', () async {
      container.listen(totalBalanceProvider, (_, __) {});
      await container.read(walletsStreamProvider.future);

      final wallets = await db.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      final cash = wallets.firstWhere((w) => w.name == 'Uang Cash');

      await db.addTransactionAndUpdateBalance(
        walletId: dana.id,
        type: TransactionType.topUp,
        amount: 250000,
      );
      await db.addTransactionAndUpdateBalance(
        walletId: cash.id,
        type: TransactionType.topUp,
        amount: 150000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(container.read(totalBalanceProvider), 400000);
    });

    test('financialSnapshotProvider menghitung pemasukan/pengeluaran bulan berjalan, kategori, tabungan, dan rencana', () async {
      container.listen(financialSnapshotProvider, (_, __) {});
      await Future.wait([
        container.read(walletsStreamProvider.future),
        container.read(allTransactionsStreamProvider.future),
        container.read(savingsGoalsStreamProvider.future),
        container.read(monthlyPlansStreamProvider.future),
      ]);

      final wallets = await db.getAllWallets();
      final dana = wallets.firstWhere((w) => w.name == 'DANA');
      final ovo = wallets.firstWhere((w) => w.name == 'OVO');

      final now = DateTime.now();
      final thisMonth = DateTime(now.year, now.month, 1, 10, 0);
      final lastMonth = DateTime(now.year, now.month - 1, 15, 10, 0);

      // Transaksi bulan lalu masuk saldo dompet, tetapi dikecualikan dari statistik bulan ini
      await db.addTransactionAndUpdateBalance(
        walletId: ovo.id,
        type: TransactionType.topUp,
        amount: 500000,
        category: TransactionCategory.salary,
        timestamp: lastMonth,
      );

      // Transaksi bulan ini
      await db.addTransactionAndUpdateBalance(
        walletId: dana.id,
        type: TransactionType.topUp,
        amount: 1000000,
        category: TransactionCategory.salary,
        timestamp: thisMonth,
      );
      await db.addTransactionAndUpdateBalance(
        walletId: dana.id,
        type: TransactionType.expense,
        amount: 200000,
        category: TransactionCategory.food,
        timestamp: thisMonth,
      );
      await db.addTransactionAndUpdateBalance(
        walletId: ovo.id,
        type: TransactionType.expense,
        amount: 100000,
        category: TransactionCategory.transport,
        timestamp: thisMonth,
      );
      // Koreksi (adjustment) mengubah saldo dompet tapi tidak dihitung sebagai income/expense
      await db.addTransactionAndUpdateBalance(
        walletId: ovo.id,
        type: TransactionType.adjustment,
        amount: 50000,
        timestamp: thisMonth,
      );

      final epochNow = now.millisecondsSinceEpoch;
      await db.insertSavingsGoal(
        SavingsGoalsCompanion.insert(
          id: 'sg-1',
          name: 'Dana Darurat',
          targetAmount: 2000000,
          currentAmount: const Value(500000),
          createdAt: epochNow,
          updatedAt: epochNow,
        ),
      );
      await db.insertMonthlyPlan(
        MonthlyPlansCompanion.insert(
          id: 'mp-1',
          title: 'Harian',
          allocationType: MonthlyPlanType.spend,
          plannedAmount: 500000,
          createdAt: epochNow,
          updatedAt: epochNow,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final snapshot = container.read(financialSnapshotProvider);
      expect(snapshot.totalWalletBalance, 1250000); // 500rb + 1jt - 200rb - 100rb + 50rb
      expect(snapshot.monthlyIncome, 1000000);
      expect(snapshot.monthlyExpense, 300000);
      expect(snapshot.netCashflow, 700000);
      expect(snapshot.savingsRate, closeTo(70.0, 0.01));
      expect(snapshot.totalSaved, 500000);
      expect(snapshot.totalSavingsTarget, 2000000);
      expect(snapshot.expenseByCategory[TransactionCategory.food], 200000);
      expect(snapshot.expenseByCategory[TransactionCategory.transport], 100000);
      expect(snapshot.savingsGoals.length, 1);
      expect(snapshot.monthlyPlans.length, 1);
    });
  });
}
