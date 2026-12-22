import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants.dart';

part 'app_database.g.dart';

/// Skema tabel Wallets
class Wallets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get colorHex => text()();
  TextColumn get maskedLabel => text()();
  TextColumn get androidPackage => text().nullable()();
  TextColumn get deepLink => text().nullable()();
  IntColumn get balance => integer().withDefault(const Constant(0))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Skema tabel Transactions
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get walletId => text().references(Wallets, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()(); // top_up, expense, adjustment
  IntColumn get amount => integer()(); // Nominal transaksi
  TextColumn get note => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))(); // manual, notification
  TextColumn get category => text().withDefault(const Constant('Lainnya'))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Skema tabel SavingsGoals (Kantong / Target Tabungan)
class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()();
  IntColumn get currentAmount => integer().withDefault(const Constant(0))();
  TextColumn get colorHex => text().withDefault(const Constant('#D4AF37'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Skema tabel MonthlyPlans (Rencana Alokasi Bulanan: Spend, Tabungan/Investasi, Tanggungan)
class MonthlyPlans extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get allocationType => text()(); // spend, savings_invest, obligation
  IntColumn get plannedAmount => integer()();
  IntColumn get realizedAmount => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Wallets, Transactions, SavingsGoals, MonthlyPlans])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e])
      : super(e ??
            driftDatabase(
              name: 'dompetku_db',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await seedDefaultWallets();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(transactions, transactions.category);
            await m.createTable(savingsGoals);
          }
          if (from < 3) {
            await m.createTable(monthlyPlans);
          }
          if (from < 4) {
            await restoreMissingDefaultWallets();
          }
        },
        beforeOpen: (details) async {
          // Aktifkan foreign keys SQLite
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Mengisi data bawaan e-wallet jika belum ada
  Future<void> seedDefaultWallets() async {
    final existing = await select(wallets).get();
    if (existing.isNotEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    const uuid = Uuid();
    for (int i = 0; i < DefaultWalletTemplates.templates.length; i++) {
      final t = DefaultWalletTemplates.templates[i];
      await into(wallets).insert(
        WalletsCompanion.insert(
          id: uuid.v4(),
          name: t.name,
          colorHex: t.colorHex,
          maskedLabel: t.maskedLabel,
          androidPackage: Value(t.androidPackage.isEmpty ? null : t.androidPackage),
          deepLink: Value(t.deepLink.isEmpty ? null : t.deepLink),
          balance: const Value(0),
          sortOrder: Value(i),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  /// Menambahkan kembali template bawaan yang hilang tanpa menghapus kartu yang sudah ada
  Future<void> restoreMissingDefaultWallets() async {
    final existing = await getAllWallets();
    final existingNames = existing.map((w) => w.name.trim().toLowerCase()).toSet();

    final now = DateTime.now().millisecondsSinceEpoch;
    const uuid = Uuid();
    int nextOrder = existing.isEmpty
        ? 0
        : existing.map((w) => w.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    for (final t in DefaultWalletTemplates.templates) {
      if (!existingNames.contains(t.name.trim().toLowerCase())) {
        await into(wallets).insert(
          WalletsCompanion.insert(
            id: uuid.v4(),
            name: t.name,
            colorHex: t.colorHex,
            maskedLabel: t.maskedLabel,
            androidPackage: Value(t.androidPackage.isEmpty ? null : t.androidPackage),
            deepLink: Value(t.deepLink.isEmpty ? null : t.deepLink),
            balance: const Value(0),
            sortOrder: Value(nextOrder++),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }
  }

  // --- QUERY WALLET ---

  Stream<List<Wallet>> watchAllWallets() {
    return (select(wallets)..orderBy([(t) => OrderingTerm(expression: t.sortOrder)])).watch();
  }

  Future<List<Wallet>> getAllWallets() {
    return (select(wallets)..orderBy([(t) => OrderingTerm(expression: t.sortOrder)])).get();
  }

  Stream<Wallet?> watchWalletById(String id) {
    return (select(wallets)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<Wallet?> getWalletById(String id) {
    return (select(wallets)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> insertWallet(WalletsCompanion wallet) {
    return into(wallets).insert(wallet);
  }

  Future<bool> updateWalletData(WalletsCompanion wallet) {
    return update(wallets).replace(wallet);
  }

  Future<int> deleteWalletById(String id) async {
    return transaction(() async {
      await (delete(transactions)..where((t) => t.walletId.equals(id))).go();
      return await (delete(wallets)..where((t) => t.id.equals(id))).go();
    });
  }

  // --- QUERY TRANSAKSI ---

  Stream<List<Transaction>> watchTransactionsForWallet(String walletId) {
    return (select(transactions)
          ..where((t) => t.walletId.equals(walletId))
          ..orderBy([(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)]))
        .watch();
  }

  Stream<List<Transaction>> watchAllTransactions() {
    return (select(transactions)
          ..orderBy([(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)]))
        .watch();
  }

  /// Menambah transaksi dan otomatis memperbarui saldo dompet dalam 1 transaksi atomic
  Future<void> addTransactionAndUpdateBalance({
    required String walletId,
    required String type, // top_up, expense, adjustment
    required int amount,
    String? note,
    String source = TransactionSource.manual,
    String category = TransactionCategory.other,
    DateTime? timestamp,
  }) async {
    await transaction(() async {
      final wallet = await getWalletById(walletId);
      if (wallet == null) throw Exception('Dompet tidak ditemukan: $walletId');

      int newBalance = wallet.balance;
      if (type == TransactionType.topUp) {
        newBalance += amount;
      } else if (type == TransactionType.expense) {
        newBalance -= amount;
      } else if (type == TransactionType.adjustment) {
        // Pada adjustment, amount adalah selisih (bisa positif atau negatif)
        newBalance += amount;
      }

      final now = timestamp?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch;
      const uuid = Uuid();

      // 1. Simpan catatan transaksi
      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: uuid.v4(),
          walletId: walletId,
          type: type,
          amount: amount,
          note: Value(note),
          source: Value(source),
          category: Value(category),
          createdAt: now,
        ),
      );

      // 2. Update saldo dompet
      await (update(wallets)..where((t) => t.id.equals(walletId))).write(
        WalletsCompanion(
          balance: Value(newBalance),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Menghapus transaksi dan mengembalikan (rollback) saldo dompet secara atomic
  Future<void> deleteTransactionAndRevertBalance(String transactionId) async {
    await transaction(() async {
      final tx = await (select(transactions)..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (tx == null) return;

      final wallet = await getWalletById(tx.walletId);
      if (wallet != null) {
        int revertedBalance = wallet.balance;
        if (tx.type == TransactionType.topUp) {
          revertedBalance -= tx.amount;
        } else if (tx.type == TransactionType.expense) {
          revertedBalance += tx.amount;
        } else if (tx.type == TransactionType.adjustment) {
          revertedBalance -= tx.amount;
        }

        await (update(wallets)..where((t) => t.id.equals(wallet.id))).write(
          WalletsCompanion(
            balance: Value(revertedBalance),
            updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
      }

      await (delete(transactions)..where((t) => t.id.equals(transactionId))).go();
    });
  }

  /// Transfer saldo antar dompet (misal E-Wallet -> Uang Cash) secara atomic dengan opsional biaya admin
  Future<void> transferBetweenWallets({
    required String fromWalletId,
    required String toWalletId,
    required int amount,
    int adminFee = 0,
    String? note,
    DateTime? timestamp,
  }) async {
    if (fromWalletId == toWalletId) {
      throw Exception('Dompet asal dan tujuan tidak boleh sama');
    }
    if (amount <= 0) {
      throw Exception('Nominal transfer harus lebih dari Rp0');
    }
    if (adminFee < 0) {
      throw Exception('Biaya admin tidak boleh negatif');
    }

    await transaction(() async {
      final fromWallet = await getWalletById(fromWalletId);
      final toWallet = await getWalletById(toWalletId);
      if (fromWallet == null || toWallet == null) {
        throw Exception('Dompet asal atau tujuan tidak ditemukan');
      }

      final txTime = timestamp ?? DateTime.now();
      final baseNote = (note != null && note.trim().isNotEmpty) ? note.trim() : null;

      await addTransactionAndUpdateBalance(
        walletId: fromWalletId,
        type: TransactionType.expense,
        amount: amount + adminFee,
        category: TransactionCategory.transfer,
        note: baseNote ??
            'Transfer ke ${toWallet.name}${adminFee > 0 ? ' (Admin Rp$adminFee)' : ''}',
        timestamp: txTime,
      );

      await addTransactionAndUpdateBalance(
        walletId: toWalletId,
        type: TransactionType.topUp,
        amount: amount,
        category: TransactionCategory.transfer,
        note: baseNote ?? 'Terima dari ${fromWallet.name}',
        timestamp: txTime,
      );
    });
  }

  /// Mengoreksi saldo dompet secara langsung dan mencatat selisihnya sebagai penyesuaian (adjustment)
  Future<void> setDirectBalance({
    required String walletId,
    required int targetBalance,
    String? note,
  }) async {
    await transaction(() async {
      final wallet = await getWalletById(walletId);
      if (wallet == null) throw Exception('Dompet tidak ditemukan');

      final diff = targetBalance - wallet.balance;
      if (diff == 0) return; // Tidak ada perubahan saldo

      await addTransactionAndUpdateBalance(
        walletId: walletId,
        type: TransactionType.adjustment,
        amount: diff,
        note: note ?? 'Penyesuaian saldo manual',
      );
    });
  }

  // --- QUERY TABUNGAN (SAVINGS GOALS) ---

  Stream<List<SavingsGoal>> watchAllSavingsGoals() {
    return (select(savingsGoals)..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).watch();
  }

  Future<List<SavingsGoal>> getAllSavingsGoals() {
    return (select(savingsGoals)..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).get();
  }

  Future<int> insertSavingsGoal(SavingsGoalsCompanion goal) {
    return into(savingsGoals).insert(goal);
  }

  Future<int> deleteSavingsGoal(String id) {
    return (delete(savingsGoals)..where((t) => t.id.equals(id))).go();
  }

  /// Menyetor dana dari dompet ke target tabungan secara atomic
  Future<void> allocateToSavings({
    required String goalId,
    required String walletId,
    required int amount,
    String? note,
  }) async {
    if (amount <= 0) throw Exception('Nominal setoran harus lebih dari 0');
    await transaction(() async {
      final goal = await (select(savingsGoals)..where((t) => t.id.equals(goalId))).getSingleOrNull();
      if (goal == null) throw Exception('Target tabungan tidak ditemukan');

      await addTransactionAndUpdateBalance(
        walletId: walletId,
        type: TransactionType.expense,
        amount: amount,
        category: TransactionCategory.savings,
        note: note ?? 'Setor tabungan: ${goal.name}',
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      await (update(savingsGoals)..where((t) => t.id.equals(goalId))).write(
        SavingsGoalsCompanion(
          currentAmount: Value(goal.currentAmount + amount),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Menarik dana dari target tabungan kembali ke dompet secara atomic
  Future<void> withdrawFromSavings({
    required String goalId,
    required String walletId,
    required int amount,
    String? note,
  }) async {
    if (amount <= 0) throw Exception('Nominal penarikan harus lebih dari 0');
    await transaction(() async {
      final goal = await (select(savingsGoals)..where((t) => t.id.equals(goalId))).getSingleOrNull();
      if (goal == null) throw Exception('Target tabungan tidak ditemukan');
      if (amount > goal.currentAmount) {
        throw Exception('Nominal penarikan melebihi saldo tabungan');
      }

      await addTransactionAndUpdateBalance(
        walletId: walletId,
        type: TransactionType.topUp,
        amount: amount,
        category: TransactionCategory.savings,
        note: note ?? 'Tarik tabungan: ${goal.name}',
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      await (update(savingsGoals)..where((t) => t.id.equals(goalId))).write(
        SavingsGoalsCompanion(
          currentAmount: Value(goal.currentAmount - amount),
          updatedAt: Value(now),
        ),
      );
    });
  }

  // --- QUERY RENCANA BULANAN (MONTHLY PLANS) ---

  Stream<List<MonthlyPlan>> watchAllMonthlyPlans() {
    return (select(monthlyPlans)..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).watch();
  }

  Future<List<MonthlyPlan>> getAllMonthlyPlans() {
    return (select(monthlyPlans)..orderBy([(t) => OrderingTerm(expression: t.createdAt)])).get();
  }

  Future<int> insertMonthlyPlan(MonthlyPlansCompanion plan) {
    return into(monthlyPlans).insert(plan);
  }

  Future<void> addMonthlyPlanRealization({
    required String planId,
    required int amount,
    String? walletId,
  }) async {
    if (amount <= 0) throw Exception('Nominal harus lebih dari 0');
    await transaction(() async {
      final plan = await (select(monthlyPlans)..where((t) => t.id.equals(planId))).getSingleOrNull();
      if (plan == null) throw Exception('Pos rencana tidak ditemukan');

      if (walletId != null) {
        final category = plan.allocationType == MonthlyPlanType.savingsInvest
            ? TransactionCategory.savings
            : plan.allocationType == MonthlyPlanType.obligation
                ? TransactionCategory.bills
                : TransactionCategory.other;
        await addTransactionAndUpdateBalance(
          walletId: walletId,
          type: TransactionType.expense,
          amount: amount,
          category: category,
          note: 'Realisasi rencana: ${plan.title}',
        );
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      await (update(monthlyPlans)..where((t) => t.id.equals(planId))).write(
        MonthlyPlansCompanion(
          realizedAmount: Value(plan.realizedAmount + amount),
          updatedAt: Value(now),
        ),
      );
    });
  }

  Future<void> resetMonthlyPlanRealizations() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await update(monthlyPlans).write(
      MonthlyPlansCompanion(
        realizedAmount: const Value(0),
        updatedAt: Value(now),
      ),
    );
  }

  Future<int> deleteMonthlyPlan(String id) {
    return (delete(monthlyPlans)..where((t) => t.id.equals(id))).go();
  }
}
