import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final NumberFormat _indonesianFormat = NumberFormat('#,###', 'id_ID');

  /// Memformat angka integer menjadi format Rupiah Indonesia, misal: Rp150.000
  /// Jika [hide] bernilai true, mengembalikan string samaran '••••••••'
  static String format(int amount, {bool hide = false, bool showSign = false}) {
    if (hide) {
      return '••••••••';
    }

    final isNegative = amount < 0;
    final absAmount = amount.abs();
    final formattedNumber = _indonesianFormat.format(absAmount);

    if (showSign) {
      if (isNegative) {
        return '-Rp$formattedNumber';
      } else if (amount > 0) {
        return '+Rp$formattedNumber';
      }
    }

    if (isNegative) {
      return '-Rp$formattedNumber';
    }

    return 'Rp$formattedNumber';
  }

  /// Menghapus semua karakter non-angka dan mem-parse menjadi integer
  static int parse(String text) {
    final cleaned = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) {
      return 0;
    }
    return int.tryParse(cleaned) ?? 0;
  }

  /// Memformat input secara dinamis saat mengetik angka
  static String formatInput(String raw) {
    final value = parse(raw);
    if (value == 0) return '';
    return _indonesianFormat.format(value);
  }
}
