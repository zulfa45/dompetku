import 'package:drift/drift.dart';
import '../db/app_database.dart';

class WalletRepository {
  final AppDatabase _db;

  WalletRepository(this._db);

  Stream<List<Wallet>> watchAllWallets() => _db.watchAllWallets();

  Future<List<Wallet>> getAllWallets() => _db.getAllWallets();

  Stream<Wallet?> watchWalletById(String id) => _db.watchWalletById(id);

  Future<Wallet?> getWalletById(String id) => _db.getWalletById(id);

  Future<int> addWallet(WalletsCompanion wallet) => _db.insertWallet(wallet);

  Future<bool> updateWallet(WalletsCompanion wallet) => _db.updateWalletData(wallet);

  Future<int> deleteWallet(String id) => _db.deleteWalletById(id);

  /// Memperbarui urutan tumpukan kartu
  Future<void> updateSortOrders(List<String> walletIds) async {
    await _db.transaction(() async {
      for (int i = 0; i < walletIds.length; i++) {
        await (_db.update(_db.wallets)..where((t) => t.id.equals(walletIds[i]))).write(
          WalletsCompanion(
            sortOrder: Value(i),
            updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
      }
    });
  }
}
