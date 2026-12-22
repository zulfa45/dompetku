import '../db/app_database.dart';
import '../../core/constants.dart';

class TransactionRepository {
  final AppDatabase _db;

  TransactionRepository(this._db);

  Stream<List<Transaction>> watchTransactionsForWallet(String walletId) {
    return _db.watchTransactionsForWallet(walletId);
  }

  Stream<List<Transaction>> watchAllTransactions() {
    return _db.watchAllTransactions();
  }

  /// Menambah transaksi dan otomatis sinkronisasi saldo
  Future<void> recordTransaction({
    required String walletId,
    required String type,
    required int amount,
    String? note,
    String source = TransactionSource.manual,
    String category = TransactionCategory.other,
    DateTime? timestamp,
  }) {
    return _db.addTransactionAndUpdateBalance(
      walletId: walletId,
      type: type,
      amount: amount,
      note: note,
      source: source,
      category: category,
      timestamp: timestamp,
    );
  }

  /// Mengoreksi saldo dompet secara langsung dan mencatat selisihnya
  Future<void> adjustBalance({
    required String walletId,
    required int targetBalance,
    String? note,
  }) {
    return _db.setDirectBalance(
      walletId: walletId,
      targetBalance: targetBalance,
      note: note,
    );
  }

  /// Menghapus transaksi dan mengembalikan saldo dompet secara atomic
  Future<void> deleteTransaction(String transactionId) {
    return _db.deleteTransactionAndRevertBalance(transactionId);
  }

  /// Transfer saldo antar dompet (dengan opsional biaya admin) secara atomic
  Future<void> transferBetweenWallets({
    required String fromWalletId,
    required String toWalletId,
    required int amount,
    int adminFee = 0,
    String? note,
    DateTime? timestamp,
  }) {
    return _db.transferBetweenWallets(
      fromWalletId: fromWalletId,
      toWalletId: toWalletId,
      amount: amount,
      adminFee: adminFee,
      note: note,
      timestamp: timestamp,
    );
  }
}
