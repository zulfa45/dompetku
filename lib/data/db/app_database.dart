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
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Wallets, Transactions])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? driftDatabase(name: 'dompetku_db'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await seedDefaultWallets();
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
          androidPackage: Value(t.androidPackage),
          deepLink: Value(t.deepLink),
          balance: const Value(0),
          sortOrder: Value(i),
          createdAt: now,
          updatedAt: now,
        ),
      );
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
}
