import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants.dart';
import '../../../core/currency_formatter.dart';
import '../../../data/db/app_database.dart';

class PocketCardHolder extends StatefulWidget {
  final List<Wallet> wallets;
  final int totalBalance;
  final bool isHidden;
  final VoidCallback onToggleHide;
  final VoidCallback onTapPocket;

  const PocketCardHolder({
    super.key,
    required this.wallets,
    required this.totalBalance,
    required this.isHidden,
    required this.onToggleHide,
    required this.onTapPocket,
  });

  @override
  State<PocketCardHolder> createState() => _PocketCardHolderState();
}

class _PocketCardHolderState extends State<PocketCardHolder>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  late final AnimationController _glowController;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _glowAnim = CurvedAnimation(parent: _glowController, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  Color _parseColor(String hex) {
    try {
      final buffer = StringBuffer();
      if (hex.length == 6 || hex.length == 7) buffer.write('ff');
      buffer.write(hex.replaceFirst('#', ''));
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return AppColors.dana;
    }
  }

  bool _isCash(Wallet? w) {
    if (w == null) return false;
    final lower = w.name.toLowerCase();
    final hasApp = (w.androidPackage?.trim().isNotEmpty ?? false) ||
        (w.deepLink?.trim().isNotEmpty ?? false);
    return !hasApp && (lower.contains('cash') || lower.contains('tunai'));
  }

  void _handleTap() {
    HapticFeedback.mediumImpact();
    setState(() => _isPressed = true);
    Future.delayed(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _isPressed = false);
      widget.onTapPocket();
    });
  }

  @override
  Widget build(BuildContext context) {
    final frontWallet = widget.wallets.isNotEmpty ? widget.wallets.first : null;
    final secondWallet = widget.wallets.length > 1 ? widget.wallets[1] : null;
    final thirdWallet = widget.wallets.length > 2 ? widget.wallets[2] : null;
    final isFrontCash = _isCash(frontWallet);

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTap: _handleTap,
      child: AnimatedBuilder(
        animation: _glowAnim,
        builder: (context, _) {
          final glowStrength = _isPressed ? 0.32 : (0.08 + 0.1 * _glowAnim.value);
          return AnimatedScale(
            scale: _isPressed ? 0.965 : 1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1D18).withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.accentEmerald.withValues(
                    alpha: _isPressed ? 0.65 : (0.2 + 0.15 * _glowAnim.value),
                  ),
                  width: _isPressed ? 1.5 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.48),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: AppColors.accentEmerald.withValues(alpha: glowStrength),
                    blurRadius: _isPressed ? 28 : 18,
                    spreadRadius: _isPressed ? 2 : 0,
                  ),
                ],
              ),
              child: SizedBox(
                height: 226,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Kartu ke-3 (Paling belakang - mengembang & miring sedikit saat diklik)
                    if (thirdWallet != null)
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        top: _isPressed ? -6 : 4,
                        left: _isPressed ? 26 : 20,
                        right: _isPressed ? 26 : 20,
                        height: 120,
                        child: AnimatedRotation(
                          turns: _isPressed ? -0.008 : 0.0,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          child: _buildPeekCard(
                            color: _parseColor(thirdWallet.colorHex),
                            opacity: 0.85,
                            isCash: _isCash(thirdWallet),
                          ),
                        ),
                      ),

                    // Kartu ke-2 (Tengah - mengembang ke kanan sedikit saat diklik)
                    if (secondWallet != null)
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        top: _isPressed ? 6 : 14,
                        left: 12,
                        right: 12,
                        height: 130,
                        child: AnimatedRotation(
                          turns: _isPressed ? 0.007 : 0.0,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          child: _buildPeekCard(
                            color: _parseColor(secondWallet.colorHex),
                            opacity: 0.92,
                            isCash: _isCash(secondWallet),
                          ),
                        ),
                      ),

                    // Kartu ke-1 (Terdepan, naik ke atas saat diklik)
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      top: _isPressed ? 16 : 26,
                      left: 6,
                      right: 6,
                      height: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isFrontCash
                                  ? const [
                                      Color(0xFF2D8A5B),
                                      Color(0xFF1B5A3B),
                                    ]
                                  : frontWallet != null
                                      ? [
                                          _parseColor(frontWallet.colorHex),
                                          _parseColor(frontWallet.colorHex).withValues(alpha: 0.75),
                                          const Color(0xFF0A2E26),
                                        ]
                                      : const [
                                          Color(0xFF108EE9),
                                          Color(0xFF0A4D68),
                                        ],
                            ),
                            border: Border.all(
                              color: isFrontCash
                                  ? const Color(0xFFD4AF37).withValues(alpha: 0.75)
                                  : Colors.white.withValues(alpha: 0.3),
                              width: isFrontCash ? 1.4 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, -2),
                              ),
                            ],
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (isFrontCash)
                                Opacity(
                                  opacity: 0.85,
                                  child: Image.asset(
                                    'assets/images/uang_cash_18rb.jpg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: isFrontCash
                                              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                                              : EdgeInsets.zero,
                                          decoration: isFrontCash
                                              ? BoxDecoration(
                                                  color: Colors.black.withValues(alpha: 0.55),
                                                  borderRadius: BorderRadius.circular(8),
                                                )
                                              : null,
                                          child: Text(
                                            frontWallet?.name ?? 'DompetKu',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: isFrontCash
                                              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                                              : EdgeInsets.zero,
                                          decoration: isFrontCash
                                              ? BoxDecoration(
                                                  color: Colors.black.withValues(alpha: 0.55),
                                                  borderRadius: BorderRadius.circular(8),
                                                )
                                              : null,
                                          child: Row(
                                            children: [
                                              Icon(
                                                isFrontCash ? Icons.payments_rounded : Icons.contactless_rounded,
                                                color: isFrontCash ? const Color(0xFFF6E7B0) : Colors.white70,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                isFrontCash ? 'Uang Tunai' : 'E-Wallet',
                                                style: TextStyle(
                                                  color: Colors.white.withValues(alpha: 0.9),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!isFrontCash) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        frontWallet?.maskedLabel ?? '•••• •••• ••••',
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.9),
                                          fontSize: 15,
                                          fontFamily: 'monospace',
                                          letterSpacing: 2.2,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Saku Dompet Depan (Emerald Glass Pocket dengan lekukan U di atas)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 132,
                      child: ClipPath(
                        clipper: _WalletPocketClipper(),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF143C31),
                                Color(0xFF0A241D),
                                Color(0xFF071713),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: AppColors.accentEmerald.withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Saldo Total',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.72),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentEmerald.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.accentEmerald.withValues(alpha: 0.35),
                                        width: 0.6,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.layers_rounded, size: 11, color: AppColors.accentEmerald),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${widget.wallets.length} Kartu • Ketuk',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.lightGold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Flexible(
                                    child: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 220),
                                      child: FittedBox(
                                        key: ValueKey('${widget.isHidden}_${widget.totalBalance}'),
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          CurrencyFormatter.format(widget.totalBalance, hide: widget.isHidden),
                                          style: const TextStyle(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      widget.onToggleHide();
                                    },
                                    borderRadius: BorderRadius.circular(16),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        widget.isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                        color: Colors.white.withValues(alpha: 0.85),
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPeekCard({required Color color, required double opacity, bool isCash = false}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isCash
              ? [
                  const Color(0xFF34B84D).withValues(alpha: opacity),
                  const Color(0xFF1F8C34).withValues(alpha: opacity),
                ]
              : [
                  color.withValues(alpha: opacity),
                  color.withValues(alpha: opacity * 0.65),
                ],
        ),
        border: Border.all(
          color: isCash
              ? const Color(0xFF101811)
              : Colors.white.withValues(alpha: 0.2),
          width: isCash ? 1.5 : 0.8,
        ),
      ),
    );
  }
}

class _WalletPocketClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const cornerRadius = 22.0;
    final notchWidth = size.width * 0.36;
    const notchDepth = 18.0;
    final centerX = size.width / 2;

    final path = Path();
    path.moveTo(0, cornerRadius);
    path.quadraticBezierTo(0, 0, cornerRadius, 0);

    // Garis kiri menuju lekukan U di tengah atas
    path.lineTo(centerX - notchWidth / 2 - 14, 0);
    path.cubicTo(
      centerX - notchWidth / 2 + 4,
      0,
      centerX - notchWidth / 2 + 12,
      notchDepth,
      centerX,
      notchDepth,
    );
    path.cubicTo(
      centerX + notchWidth / 2 - 12,
      notchDepth,
      centerX + notchWidth / 2 - 4,
      0,
      centerX + notchWidth / 2 + 14,
      0,
    );

    path.lineTo(size.width - cornerRadius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, cornerRadius);
    path.lineTo(size.width, size.height - cornerRadius);
    path.quadraticBezierTo(size.width, size.height, size.width - cornerRadius, size.height);
    path.lineTo(cornerRadius, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - cornerRadius);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
