import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/currency_formatter.dart';
import '../../data/providers.dart';
import '../../platform/notification_parser.dart';
import '../../platform/notifications.dart';
import '../wallet/widgets/leather_background.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool? usedCloudAi;

  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.usedCloudAi,
  });
}

class AiAgentScreen extends ConsumerStatefulWidget {
  const AiAgentScreen({super.key});

  @override
  ConsumerState<AiAgentScreen> createState() => _AiAgentScreenState();
}

class _AiAgentScreenState extends ConsumerState<AiAgentScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _hasApiKey = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkApiKeyStatus();
    _messages.add(
      const _ChatMessage(
        text: 'Halo! Saya **DompetKu AI Agent**.\n\n'
            'Saya dapat membantu menganalisis arus kas, menyarankan strategi tabungan, dan memvalidasi notifikasi e-wallet agar promo tidak salah terbaca sebagai transaksi.',
        isUser: false,
        usedCloudAi: false,
      ),
    );
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _checkApiKeyStatus() async {
    final hasKey = await ref.read(aiAgentServiceProvider).hasApiKey();
    if (mounted) {
      setState(() => _hasApiKey = hasKey);
    }
  }

  Future<void> _sendQuestion([String? preset]) async {
    final text = (preset ?? _inputController.text).trim();
    if (text.isEmpty || _isLoading) return;

    if (preset == null) _inputController.clear();
    HapticFeedback.lightImpact();

    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
      _isLoading = true;
    });
    _scrollToBottom();

    final snapshot = ref.read(financialSnapshotProvider);
    final aiService = ref.read(aiAgentServiceProvider);

    // Jika mode offline (belum ada API Key), gunakan parser transaksi lokal
    if (!_hasApiKey) {
      final chatTx = aiService.parseOfflineChatTransaction(text, snapshot.wallets);
      if (chatTx != null) {
        await ref.read(transactionRepositoryProvider).recordTransaction(
              walletId: chatTx.wallet.id,
              type: chatTx.type,
              amount: chatTx.amount,
              category: chatTx.category,
              note: chatTx.note,
              timestamp: DateTime.now(),
            );
        if (!mounted) return;
        final isExpense = chatTx.type == TransactionType.expense;
        setState(() {
          _messages.add(
            _ChatMessage(
              text: '✅ **${isExpense ? 'Pengeluaran' : 'Pemasukan'} Hari Ini Tercatat!**\n\n'
                  '• Nominal: **${CurrencyFormatter.format(chatTx.amount)}**\n'
                  '• Dompet: **${chatTx.wallet.name}**\n'
                  '• Kategori: **${chatTx.category}**\n'
                  '• Catatan: ${chatTx.note}',
              isUser: false,
              usedCloudAi: false,
            ),
          );
          _isLoading = false;
        });
        _scrollToBottom();
        return;
      }
    }

    final history = _messages
        .take(_messages.length - 1)
        .map((m) => (isUser: m.isUser, text: m.text))
        .toList();

    final reply = await aiService.askAdvisor(
      question: text,
      snapshot: snapshot,
      history: history,
    );

    // Cek apakah Gemini AI menyertakan perintah pencatatan [[RECORD:...]]
    String replyText = reply.text;
    final recordMatch = RegExp(r'\[\[RECORD:([^\]]+)\]\]').firstMatch(replyText);
    if (recordMatch != null && snapshot.wallets.isNotEmpty) {
      final parts = recordMatch.group(1)!.split('|');
      if (parts.length >= 5) {
        final type = parts[0].trim() == TransactionType.topUp
            ? TransactionType.topUp
            : TransactionType.expense;
        final amount = int.tryParse(parts[1].trim()) ?? 0;
        final walletName = parts[2].trim().toLowerCase();
        final category = parts[3].trim();
        final note = parts[4].trim();

        if (amount > 0) {
          final wallet = snapshot.wallets
                  .where((w) => w.name.toLowerCase() == walletName)
                  .firstOrNull ??
              snapshot.wallets.first;
          await ref.read(transactionRepositoryProvider).recordTransaction(
                walletId: wallet.id,
                type: type,
                amount: amount,
                category: category.isNotEmpty ? category : TransactionCategory.other,
                note: note.isNotEmpty ? note : null,
                timestamp: DateTime.now(),
              );
          replyText = replyText.replaceAll(recordMatch.group(0)!, '').trim();
          replyText +=
              '\n\n✅ *Tercatat ke **${wallet.name}** (${CurrencyFormatter.format(amount)})*';
        }
      }
    }

    if (!mounted) return;
    final displayText = reply.errorMessage != null
        ? '⚠️ *Koneksi AI Cloud gagal (${reply.errorMessage}), beralih ke Offline Engine:*\n\n$replyText'
        : replyText;
    setState(() {
      _messages.add(
        _ChatMessage(
          text: displayText,
          isUser: false,
          usedCloudAi: reply.usedCloudAi,
        ),
      );
      _isLoading = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DompetKu AI Agent'),
        actions: [
          IconButton(
            tooltip: 'Uji Validasi Notifikasi AI',
            icon: const Icon(Icons.notifications_paused_outlined, color: AppColors.lightGold),
            onPressed: _showNotifTesterDialog,
          ),
          IconButton(
            tooltip: 'Konfigurasi Gemini API Key',
            icon: Icon(
              Icons.key_rounded,
              color: _hasApiKey ? AppColors.income : AppColors.accentGold,
            ),
            onPressed: _showApiKeyDialog,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: LeatherBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Status Banner Mode Hybrid
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (_hasApiKey ? AppColors.income : AppColors.accentGold)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _hasApiKey ? Icons.auto_awesome_rounded : Icons.offline_bolt_rounded,
                      color: _hasApiKey ? AppColors.income : AppColors.accentGold,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _hasApiKey
                            ? 'Mode Hybrid Aktif: Gemini AI + Fallback Offline'
                            : 'Mode Offline Aktif (Rule-Based). Ketuk ikon kunci untuk menghubungkan Gemini API.',
                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),

              // Quick Prompts
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    'Beli makan 25rb pakai Uang Cash',
                    'Analisis keuangan bulan ini',
                    'Kategori apa yang paling boros?',
                    'Saran target tabungan saya',
                  ].map((prompt) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(prompt, style: const TextStyle(fontSize: 12)),
                        backgroundColor: AppColors.surfaceVariant,
                        side: BorderSide(color: AppColors.accentGold.withValues(alpha: 0.3)),
                        onPressed: () => _sendQuestion(prompt),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Daftar Pesan
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_isLoading ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _messages.length) {
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.accentGold,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('AI Agent sedang menganalisis...', style: TextStyle(color: Colors.white60, fontSize: 12)),
                            ],
                          ),
                        ),
                      );
                    }

                    final msg = _messages[index];
                    return Align(
                      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.82,
                        ),
                        decoration: BoxDecoration(
                          color: msg.isUser
                              ? AppColors.accentGold.withValues(alpha: 0.2)
                              : AppColors.surfaceElevated.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: msg.isUser
                                ? AppColors.accentGold.withValues(alpha: 0.5)
                                : Colors.white12,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              msg.text,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45),
                            ),
                            if (!msg.isUser && msg.usedCloudAi != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                msg.usedCloudAi! ? '⚡ Gemini AI' : '🔒 Offline Engine',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: msg.usedCloudAi! ? AppColors.income : Colors.white38,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Input Bar
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.95),
                  border: const Border(top: BorderSide(color: Colors.white10)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendQuestion(),
                        decoration: const InputDecoration(
                          hintText: 'Tanya soal pengeluaran, tabungan, atau cashflow...',
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.accentGold,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.send_rounded),
                      onPressed: () => _sendQuestion(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showApiKeyDialog() async {
    final existingKey = await ref.read(settingsRepositoryProvider).getGeminiApiKey();
    final ctrl = TextEditingController(text: existingKey ?? '');

    if (!mounted) return;
    bool isTesting = false;
    String? testError;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Gemini / Vertex AI Key'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mendukung Google AI Studio (AIza...) maupun Vertex AI Express (AQ....). Kosongkan untuk mode 100% offline.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'API Key',
                  hintText: 'AIza... atau AQ....',
                ),
              ),
              if (testError != null) ...[
                const SizedBox(height: 10),
                Text(
                  testError!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isTesting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isTesting
                  ? null
                  : () async {
                      final key = ctrl.text.trim();
                      if (key.isEmpty) {
                        await ref.read(settingsRepositoryProvider).setGeminiApiKey(null);
                        await _checkApiKeyStatus();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        return;
                      }

                      setDialogState(() {
                        isTesting = true;
                        testError = null;
                      });

                      final err = await ref.read(aiAgentServiceProvider).testApiKey(key);
                      if (!ctx.mounted) return;
                      if (err == null) {
                        await ref.read(settingsRepositoryProvider).setGeminiApiKey(key);
                        await _checkApiKeyStatus();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('API Key terhubung dan disimpan!')),
                          );
                        }
                      } else {
                        setDialogState(() {
                          isTesting = false;
                          testError = 'Gagal terhubung: $err';
                        });
                      }
                    },
              child: isTesting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Text('Tes & Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotifTesterDialog() {
    final titleCtrl = TextEditingController(text: 'Promo Top Up!');
    final textCtrl = TextEditingController(text: 'Berhasil! Klaim voucher cashback Rp50.000 sekarang');
    String? resultText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Uji Validasi Notifikasi AI'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Judul Notifikasi'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Isi Notifikasi'),
                ),
                if (resultText != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(resultText!, style: const TextStyle(fontSize: 12, color: AppColors.lightGold)),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Tutup'),
            ),
            ElevatedButton(
              onPressed: () async {
                final wallets = await ref.read(walletRepositoryProvider).getAllWallets();
                final notif = TransactionNotification(
                  packageName: 'id.dana',
                  title: titleCtrl.text.trim(),
                  text: textCtrl.text.trim(),
                  timestamp: DateTime.now(),
                );
                final local = NotificationParser.parse(notif, wallets);
                final finalRes = await ref.read(aiAgentServiceProvider).validateNotification(
                      notification: notif,
                      availableWallets: wallets,
                      localParsed: local,
                    );
                setState(() {
                  resultText = 'Status: ${finalRes.status.name.toUpperCase()}\n'
                      'Tipe: ${finalRes.type}\n'
                      'Nominal: Rp${finalRes.amount}\n'
                      'Dompet: ${finalRes.walletName ?? '-'}';
                });
              },
              child: const Text('Uji Sekarang'),
            ),
          ],
        ),
      ),
    );
  }
}
