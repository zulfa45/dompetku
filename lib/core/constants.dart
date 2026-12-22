import 'package:flutter/material.dart';

/// Konstanta warna dan palet mewah (exclusive) aplikasi DompetKu
class AppColors {
  // Latar belakang dompet modern (Obsidian Emerald & Deep Forest Glass)
  static const Color midnightDark = Color(0xFF050D0B);
  static const Color midnightMedium = Color(0xFF091915);
  static const Color midnightLight = Color(0xFF102A23);
  static const Color midnightStitch = Color(0xFF1E463B);

  // Kulit klasik cokelat tua
  static const Color leatherDark = Color(0xFF1F1412);
  static const Color leatherMedium = Color(0xFF2C1E1B);
  static const Color leatherLight = Color(0xFF3E2723);
  static const Color leatherStitch = Color(0xFF5D4037);

  // Surface & background eksklusif (Emerald Dark Glassmorphism)
  static const Color background = Color(0xFF050D0B);
  static const Color surface = Color(0xFF0A1B16);
  static const Color surfaceVariant = Color(0xFF112922);
  static const Color surfaceElevated = Color(0xFF132F27);
  static const Color outline = Color(0xFF214A3E);

  // Aksen Utama (Emerald Mint Glow & Champagne Gold)
  static const Color accentEmerald = Color(0xFF2EE59D);
  static const Color accentGold = Color(0xFF2EE59D);
  static const Color lightGold = Color(0xFFA7F3D0);
  static const Color darkGold = Color(0xFF059669);
  static const Color goldGlow = Color(0x332EE59D);
  static const Color chipGold = Color(0xFFE5C158);
  static const Color chipSilver = Color(0xFFE2E8F0);

  // Status transaksi
  static const Color income = Color(0xFF10B981);
  static const Color expense = Color(0xFFF43F5E);
  static const Color adjustment = Color(0xFF38BDF8);

  // Palet kartu bawaan
  static const Color dana = Color(0xFF108EE9);
  static const Color ovo = Color(0xFF4C3494);
  static const Color gopay = Color(0xFF00AED6);
  static const Color shopeepay = Color(0xFFEE4D2D);

  // Palet pilihan warna untuk kartu kustom
  static const List<Color> customCardPalette = [
    Color(0xFF108EE9), // Biru DANA
    Color(0xFF4C3494), // Ungu OVO
    Color(0xFF00AED6), // Teal GoPay
    Color(0xFFEE4D2D), // Oranye ShopeePay
    Color(0xFF059669), // Hijau Zamrud
    Color(0xFF16A34A), // Hijau Daun
    Color(0xFFBE185D), // Magenta Ruby
    Color(0xFF7C3AED), // Ungu Imperial
    Color(0xFFEA580C), // Deep Orange
    Color(0xFFD97706), // Amber Emas
    Color(0xFF475569), // Slate
    Color(0xFF0F172A), // Midnight Onyx
  ];
}

/// Template e-wallet bawaan sesuai PRD
class WalletTemplate {
  final String name;
  final String colorHex;
  final String maskedLabel;
  final String androidPackage;
  final String deepLink;
  final String description;

  const WalletTemplate({
    required this.name,
    required this.colorHex,
    required this.maskedLabel,
    required this.androidPackage,
    required this.deepLink,
    required this.description,
  });
}

class DefaultWalletTemplates {
  static const List<WalletTemplate> templates = [
    WalletTemplate(
      name: 'DANA',
      colorHex: '#108EE9',
      maskedLabel: '•••• 1089',
      androidPackage: 'id.dana',
      deepLink: 'dana://',
      description: 'Dompet digital DANA Indonesia',
    ),
    WalletTemplate(
      name: 'OVO',
      colorHex: '#4C3494',
      maskedLabel: '•••• 0812',
      androidPackage: 'ovo.id',
      deepLink: 'ovo://',
      description: 'Dompet digital OVO Indonesia',
    ),
    WalletTemplate(
      name: 'GoPay',
      colorHex: '#00AED6',
      maskedLabel: '•••• 2580',
      androidPackage: 'com.gojek.app',
      deepLink: 'gojek://',
      description: 'GoPay via Gojek / GoPay App',
    ),
    WalletTemplate(
      name: 'ShopeePay',
      colorHex: '#EE4D2D',
      maskedLabel: '•••• 7712',
      androidPackage: 'com.shopee.id',
      deepLink: 'shopeepay://',
      description: 'ShopeePay via aplikasi Shopee',
    ),
    WalletTemplate(
      name: 'Uang Cash',
      colorHex: '#059669',
      maskedLabel: 'TUNAI • IDR',
      androidPackage: '',
      deepLink: '',
      description: 'Uang tunai di dompet fisik Anda',
    ),
  ];
}

/// Tipe transaksi
class TransactionType {
  static const String topUp = 'top_up';
  static const String expense = 'expense';
  static const String adjustment = 'adjustment';

  static String getLabel(String type) {
    switch (type) {
      case topUp:
        return 'Top Up';
      case expense:
        return 'Pengeluaran';
      case adjustment:
        return 'Penyesuaian';
      default:
        return type;
    }
  }
}

/// Sumber transaksi
class TransactionSource {
  static const String manual = 'manual';
  static const String notification = 'notification';
}

/// Kategori transaksi untuk manajemen arus kas
class TransactionCategory {
  static const String food = 'Makanan & Minuman';
  static const String transport = 'Transportasi';
  static const String shopping = 'Belanja';
  static const String bills = 'Tagihan & Utilitas';
  static const String entertainment = 'Hiburan';
  static const String transfer = 'Transfer';
  static const String salary = 'Gaji & Pemasukan';
  static const String savings = 'Tabungan';
  static const String other = 'Lainnya';

  static const List<String> expenseCategories = [
    food,
    transport,
    shopping,
    bills,
    entertainment,
    transfer,
    savings,
    other,
  ];

  static const List<String> incomeCategories = [
    salary,
    transfer,
    savings,
    other,
  ];
}

/// Tipe alokasi untuk Rencana Bulanan
class MonthlyPlanType {
  static const String spend = 'spend';
  static const String savingsInvest = 'savings_invest';
  static const String obligation = 'obligation';

  static String getLabel(String type) {
    switch (type) {
      case spend:
        return 'Uang Bisa Dipakai (Spend)';
      case savingsInvest:
        return 'Tabungan & Investasi';
      case obligation:
        return 'Tanggungan & Kewajiban';
      default:
        return type;
    }
  }
}
