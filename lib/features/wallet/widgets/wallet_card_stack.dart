import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants.dart';
import '../../../data/db/app_database.dart';
import 'wallet_card_widget.dart';

class WalletCardStack extends StatefulWidget {
  final List<Wallet> wallets;
  final bool isHidden;
  final ValueChanged<Wallet> onCardTapped;
  final ValueChanged<Wallet> onOpenApp;
  final ValueChanged<Wallet>? onAddTransaction;

  const WalletCardStack({
    super.key,
    required this.wallets,
    required this.isHidden,
    required this.onCardTapped,
    required this.onOpenApp,
    this.onAddTransaction,
  });

  @override
  State<WalletCardStack> createState() => _WalletCardStackState();
}

class _WalletCardStackState extends State<WalletCardStack> {
  int? _selectedCardIndex;

  // Kurva animasi pegas mewah (buttery smooth luxury spring easing)
  static const Curve _smoothCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Duration _animDuration = Duration(milliseconds: 380);

  void _selectCard(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedCardIndex == index) {
        // Ketukan kedua pada kartu yang sama: buka detail
        widget.onCardTapped(widget.wallets[index]);
      } else {
        _selectedCardIndex = index;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.wallets.isEmpty) {
      return const SizedBox.shrink();
    }

    final totalCards = widget.wallets.length;
    const double slotHeaderHeight = 68.0;
    const double cardHeight = 206.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(left: 16, right: 16, top: 10, bottom: 90),
      child: Column(
        children: [
          // Tumpukan slot kartu dompet fisik dengan animasi halus
          SizedBox(
            height: _calculateStackHeight(totalCards, slotHeaderHeight, cardHeight),
            child: Stack(
              clipBehavior: Clip.none,
              children: List.generate(totalCards, (index) {
                final wallet = widget.wallets[index];
                final isSelected = _selectedCardIndex == index;
                final double topPosition = _calculateCardTop(
                  index: index,
                  selectedIndex: _selectedCardIndex,
                  slotHeader: slotHeaderHeight,
                  cardHeight: cardHeight,
                );

                return AnimatedPositioned(
                  key: ValueKey(wallet.id),
                  duration: _animDuration,
                  curve: _smoothCurve,
                  top: topPosition,
                  left: 0,
                  right: 0,
                  child: AnimatedScale(
                    duration: _animDuration,
                    curve: _smoothCurve,
                    scale: isSelected ? 1.025 : 1.0,
                    child: WalletCardWidget(
                      wallet: wallet,
                      isHidden: widget.isHidden,
                      isSelected: isSelected,
                      showOpenButton: isSelected,
                      onTap: () => _selectCard(index),
                      onOpenApp: () => widget.onOpenApp(wallet),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Action Bar Mewah (Slide-up secara halus saat kartu dipilih)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: _smoothCurve,
            switchOutCurve: Curves.easeOut,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.18),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: _selectedCardIndex != null && _selectedCardIndex! < widget.wallets.length
                ? _buildSelectedCardQuickMenu(widget.wallets[_selectedCardIndex!])
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// Menu Cepat Mewah untuk kartu terpilih
  Widget _buildSelectedCardQuickMenu(Wallet wallet) {
    return Container(
      key: ValueKey(wallet.id),
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.accentGold,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    wallet.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () => setState(() => _selectedCardIndex = null),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 18, color: Colors.white.withValues(alpha: 0.6)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              // Tombol Buka App (hanya jika dompet memiliki aplikasi eksternal)
              if ((wallet.androidPackage?.trim().isNotEmpty ?? false) ||
                  (wallet.deepLink?.trim().isNotEmpty ?? false)) ...[
                Expanded(
                  flex: 4,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      widget.onOpenApp(wallet);
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 17),
                    label: const Text('Buka App'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentEmerald,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ] else if (widget.onAddTransaction != null) ...[
                // Untuk Uang Cash / Dompet offline, tombol utama langsung Catat Transaksi
                Expanded(
                  flex: 4,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      widget.onAddTransaction!(wallet);
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                    label: const Text('Catat'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentEmerald,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              // Tombol Detail & Riwayat
              Expanded(
                flex: 4,
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onCardTapped(wallet);
                  },
                  icon: const Icon(Icons.receipt_long_rounded, size: 17),
                  label: const Text('Detail & Riwayat'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double _calculateCardTop({
    required int index,
    required int? selectedIndex,
    required double slotHeader,
    required double cardHeight,
  }) {
    if (selectedIndex == null) {
      return index * slotHeader;
    }

    if (index < selectedIndex) {
      return index * slotHeader;
    } else if (index == selectedIndex) {
      // Kartu terpilih sedikit terangkat ke atas keluar dari slotnya
      return (index * slotHeader) - 12;
    } else {
      // Kartu di bawah kartu terpilih bergeser ke bawah dengan ruang ekstra
      return (index * slotHeader) + (cardHeight - slotHeader) + 12;
    }
  }

  double _calculateStackHeight(int count, double slotHeader, double cardHeight) {
    if (count == 0) return 0;
    if (_selectedCardIndex != null) {
      return ((count - 1) * slotHeader) + cardHeight + (cardHeight - slotHeader) + 36;
    }
    return ((count - 1) * slotHeader) + cardHeight + 24;
  }
}
