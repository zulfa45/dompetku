import 'package:flutter/material.dart';
import '../../../core/constants.dart';
import '../../../core/currency_formatter.dart';
import '../../../data/db/app_database.dart';

class WalletCardWidget extends StatelessWidget {
  final Wallet wallet;
  final bool isHidden;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onOpenApp;
  final bool showOpenButton;

  const WalletCardWidget({
    super.key,
    required this.wallet,
    this.isHidden = false,
    this.isSelected = false,
    this.onTap,
    this.onOpenApp,
    this.showOpenButton = false,
  });

  Color _parseCardColor(String hex) {
    try {
      final buffer = StringBuffer();
      if (hex.length == 6 || hex.length == 7) buffer.write('ff');
      buffer.write(hex.replaceFirst('#', ''));
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return AppColors.dana;
    }
  }

  bool get _isCashWallet {
    final lower = wallet.name.toLowerCase();
    final hasApp = (wallet.androidPackage?.trim().isNotEmpty ?? false) ||
        (wallet.deepLink?.trim().isNotEmpty ?? false);
    return !hasApp && (lower.contains('cash') || lower.contains('tunai'));
  }

  @override
  Widget build(BuildContext context) {
    if (_isCashWallet) {
      return _buildCashBanknoteCard(context);
    }

    final baseColor = _parseCardColor(wallet.colorHex);
    final darkerColor = HSLColor.fromColor(baseColor)
        .withLightness((HSLColor.fromColor(baseColor).lightness * 0.70).clamp(0.0, 1.0))
        .toColor();
    final lighterColor = HSLColor.fromColor(baseColor)
        .withLightness((HSLColor.fromColor(baseColor).lightness * 1.18).clamp(0.0, 1.0))
        .toColor();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        splashColor: Colors.white12,
        highlightColor: Colors.white.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.fastOutSlowIn,
          height: 206,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                lighterColor,
                baseColor,
                darkerColor,
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
            boxShadow: [
              // Bayangan fisik lembut
              BoxShadow(
                color: Colors.black.withValues(alpha: isSelected ? 0.65 : 0.35),
                blurRadius: isSelected ? 24 : 12,
                spreadRadius: isSelected ? 2 : 0,
                offset: Offset(0, isSelected ? 12 : 6),
              ),
              // Pendaran emas halus pada kartu yang dipilih
              if (isSelected)
                BoxShadow(
                  color: AppColors.accentGold.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, -2),
                ),
            ],
            border: Border.all(
              color: isSelected
                  ? AppColors.lightGold.withValues(alpha: 0.75)
                  : Colors.white.withValues(alpha: 0.20),
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                // Ornamen kilau geometris diagonal (Luxury Sheen)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LuxuryCardSheenPainter(),
                  ),
                ),

                // Lingkaran aksen hologram
                Positioned(
                  top: -50,
                  right: -40,
                  child: Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // Konten Kartu
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Baris Atas: Badge Nama Dompet & Gelombang Contactless Emas
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                                width: 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.accentGold,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  wallet.name.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'EXCLUSIVE',
                                  style: TextStyle(
                                    color: AppColors.lightGold,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.contactless_rounded,
                                color: AppColors.lightGold,
                                size: 26,
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Baris Tengah: Chip ATM Logam Mewah
                      Row(
                        children: [
                          _buildExclusiveCardChip(),
                        ],
                      ),

                      // Baris Bawah: Saldo Rupiah & Nomor Samaran Terembos
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'SALDO TERSEDIA',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.70),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                    if (isSelected) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: AppColors.income,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    CurrencyFormatter.format(wallet.balance, hide: isHidden),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 29,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black45,
                                          offset: Offset(0, 2),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  wallet.maskedLabel.isNotEmpty ? wallet.maskedLabel : '•••• ••••',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2.6,
                                    fontFamily: 'monospace',
                                    shadows: const [
                                      Shadow(
                                        color: Colors.black54,
                                        offset: Offset(0, 1),
                                        blurRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (showOpenButton &&
                              onOpenApp != null &&
                              ((wallet.androidPackage?.trim().isNotEmpty ?? false) ||
                                  (wallet.deepLink?.trim().isNotEmpty ?? false)))
                            ElevatedButton.icon(
                              onPressed: onOpenApp,
                              icon: const Icon(Icons.open_in_new_rounded, size: 16),
                              label: const Text('Buka App'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.lightGold,
                                foregroundColor: Colors.black,
                                elevation: 6,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                minimumSize: const Size(0, 38),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Desain khusus berbentuk uang kertas pecahan 18.000 untuk Uang Cash
  Widget _buildCashBanknoteCard(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: Colors.white12,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 340),
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          height: 206,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: const Color(0xFF1F6B48),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isSelected ? 0.65 : 0.35),
                blurRadius: isSelected ? 24 : 12,
                spreadRadius: isSelected ? 2 : 0,
                offset: Offset(0, isSelected ? 12 : 6),
              ),
              if (isSelected)
                BoxShadow(
                  color: AppColors.accentEmerald.withValues(alpha: 0.4),
                  blurRadius: 18,
                  offset: const Offset(0, -2),
                ),
            ],
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFF6E7B0)
                  : const Color(0xFFD4AF37).withValues(alpha: 0.65),
              width: isSelected ? 2.0 : 1.3,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                // Gambar Uang Kertas 18.000
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/uang_cash_18rb.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF2D8A5B), Color(0xFF1B5A3B)],
                        ),
                      ),
                    ),
                  ),
                ),

                // Shading halus di sisi kiri bawah agar teks saldo kontras & jelas
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.58),
                        ],
                        stops: const [0.35, 0.65, 1.0],
                      ),
                    ),
                  ),
                ),

                // Konten Teks & Saldo (di sisi kiri bawah agar potret & angka 18000 / 18 RB tetap terlihat jelas)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        constraints: const BoxConstraints(maxWidth: 225),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A2418).withValues(alpha: 0.84),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.payments_rounded, color: Color(0xFFF6E7B0), size: 13),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    wallet.name.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFF6E7B0),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentEmerald.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'UANG TUNAI',
                                    style: TextStyle(
                                      color: AppColors.accentEmerald,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.format(wallet.balance, hide: isHidden),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              wallet.maskedLabel.isNotEmpty ? wallet.maskedLabel : 'TUNAI • IDR',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Chip kartu ATM logam bergaris sirkuit ultra-realistis
  Widget _buildExclusiveCardChip() {
    return Container(
      width: 44,
      height: 34,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF6E7B0), // Gold highlight
            AppColors.chipGold,
            Color(0xFFB8860B), // Deep gold
          ],
        ),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: const Color(0xFF8B6508),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          Center(
            child: Container(
              width: 26,
              height: 20,
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFF6B4E06),
                  width: 0.8,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 16,
            child: Container(
              height: 0.8,
              color: const Color(0xFF6B4E06),
            ),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            left: 21,
            child: Container(
              width: 0.8,
              color: const Color(0xFF6B4E06),
            ),
          ),
        ],
      ),
    );
  }
}

class _LuxuryCardSheenPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.16),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.08),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.75, 0)
      ..lineTo(size.width * 0.35, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
