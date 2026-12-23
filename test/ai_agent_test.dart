import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dompetku/core/constants.dart';
import 'package:dompetku/data/db/app_database.dart';
import 'package:dompetku/data/repositories/settings_repository.dart';
import 'package:dompetku/platform/ai_agent_service.dart';
import 'package:dompetku/platform/notification_parser.dart';
import 'package:dompetku/platform/notifications.dart';

typedef _MockResponder = ({int statusCode, String body}) Function(Uri uri, String requestBody);

class _MockHttpOverrides extends HttpOverrides {
  final _MockResponder responder;
  final List<Uri> requestedUris = [];

  _MockHttpOverrides(this.responder);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _MockHttpClient(responder, requestedUris);
  }
}

class _MockHttpClient implements HttpClient {
  final _MockResponder responder;
  final List<Uri> requestedUris;

  @override
  Duration? connectionTimeout;

  _MockHttpClient(this.responder, this.requestedUris);

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    requestedUris.add(url);
    return _MockHttpClientRequest(url, responder);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClientRequest implements HttpClientRequest {
  final Uri url;
  final _MockResponder responder;
  final _MockHttpHeaders _headers = _MockHttpHeaders();
  final StringBuffer _bodyBuffer = StringBuffer();

  _MockHttpClientRequest(this.url, this.responder);

  @override
  HttpHeaders get headers => _headers;

  @override
  void write(Object? object) {
    if (object != null) _bodyBuffer.write(object);
  }

  @override
  Future<HttpClientResponse> close() async {
    final res = responder(url, _bodyBuffer.toString());
    return _MockHttpClientResponse(res.statusCode, res.body);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  ContentType? contentType;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockHttpClientResponse(this.statusCode, String body) : _bytes = utf8.encode(body);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleWallets = [
    Wallet(
      id: 'w-cash',
      name: 'Uang Cash',
      colorHex: '#059669',
      maskedLabel: 'TUNAI • IDR',
      androidPackage: null,
      deepLink: null,
      balance: 200000,
      sortOrder: 0,
      createdAt: 0,
      updatedAt: 0,
    ),
    Wallet(
      id: 'w-dana',
      name: 'DANA',
      colorHex: '#108EE9',
      maskedLabel: '•••• 1089',
      androidPackage: 'id.dana',
      deepLink: 'dana://',
      balance: 500000,
      sortOrder: 1,
      createdAt: 0,
      updatedAt: 0,
    ),
    Wallet(
      id: 'w-shopee',
      name: 'ShopeePay',
      colorHex: '#EE4D2D',
      maskedLabel: '•••• 7712',
      androidPackage: 'com.shopee.id',
      deepLink: 'shopeepay://',
      balance: 100000,
      sortOrder: 2,
      createdAt: 0,
      updatedAt: 0,
    ),
  ];

  late SettingsRepository settingsRepo;
  late AiAgentService aiService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    settingsRepo = SettingsRepository(prefs, const FlutterSecureStorage());
    aiService = AiAgentService(settingsRepo);
  });

  group('FinancialSnapshot & API Key Status Tests', () {
    test('Menghitung netCashflow dan savingsRate dengan aman termasuk saat pemasukan 0', () {
      const zeroIncome = FinancialSnapshot(
        totalWalletBalance: 100000,
        monthlyIncome: 0,
        monthlyExpense: 50000,
        totalSaved: 0,
        totalSavingsTarget: 0,
        expenseByCategory: {},
        wallets: [],
        savingsGoals: [],
      );
      expect(zeroIncome.netCashflow, -50000);
      expect(zeroIncome.savingsRate, 0);

      const healthy = FinancialSnapshot(
        totalWalletBalance: 1000000,
        monthlyIncome: 4000000,
        monthlyExpense: 1000000,
        totalSaved: 500000,
        totalSavingsTarget: 1000000,
        expenseByCategory: {},
        wallets: [],
        savingsGoals: [],
      );
      expect(healthy.netCashflow, 3000000);
      expect(healthy.savingsRate, closeTo(75.0, 0.01));
    });

    test('hasApiKey dan testApiKey menangani key kosong dengan benar', () async {
      expect(await aiService.hasApiKey(), false);
      expect(await aiService.testApiKey('   '), 'API Key kosong.');

      await settingsRepo.setGeminiApiKey('AIzaDummy123');
      expect(await aiService.hasApiKey(), true);
    });
  });

  group('AiAgentService Offline Chat Transaction Parser Tests', () {
    test('Mendukung satuan jt/juta, rb/ribu/k, nominal Rp, alias dompet, dan seluruh kategori', () {
      final t1 = aiService.parseOfflineChatTransaction('Beli helm 1.5jt pakai shopee', sampleWallets);
      expect(t1?.amount, 1500000);
      expect(t1?.wallet.id, 'w-shopee');
      expect(t1?.category, TransactionCategory.shopping);

      final t2 = aiService.parseOfflineChatTransaction('Bayar parkir 5k pakai tunai', sampleWallets);
      expect(t2?.amount, 5000);
      expect(t2?.wallet.id, 'w-cash');
      expect(t2?.category, TransactionCategory.transport);

      final t3 = aiService.parseOfflineChatTransaction('Bayar listrik Rp 120.000 via DANA', sampleWallets);
      expect(t3?.amount, 120000);
      expect(t3?.wallet.id, 'w-dana');
      expect(t3?.category, TransactionCategory.bills);

      final t4 = aiService.parseOfflineChatTransaction('Keluar nonton bioskop 50 ribu', sampleWallets);
      expect(t4?.amount, 50000);
      expect(t4?.wallet.id, 'w-cash'); // Default ke Uang Cash
      expect(t4?.category, TransactionCategory.entertainment);

      final t5 = aiService.parseOfflineChatTransaction('Terima transfer 2,5 juta ke DANA', sampleWallets);
      expect(t5?.type, TransactionType.topUp);
      expect(t5?.amount, 2500000);
      expect(t5?.category, TransactionCategory.transfer);
    });

    test('Mengabaikan daftar dompet kosong, pertanyaan, dan pesan tanpa nominal/trigger', () {
      expect(aiService.parseOfflineChatTransaction('Beli kopi 20rb', []), isNull);
      expect(aiService.parseOfflineChatTransaction('Berapa beli makan 20rb?', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransaction('Bagaimana cara hemat beli bensin?', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransaction('Analisis beli kopi 20rb', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransaction('Agenda harian saja 50rb', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransaction('Beli makan siang tadi', sampleWallets), isNull);
    });

    test('parseOfflineChatTransfer mengenali urutan dompet asal/tujuan dan alias dompet', () {
      final tr1 = aiService.parseOfflineChatTransfer('Transfer 100rb dari DANA ke Uang Cash', sampleWallets);
      expect(tr1, isNotNull);
      expect(tr1!.amount, 100000);
      expect(tr1.fromWallet.id, 'w-dana');
      expect(tr1.toWallet.id, 'w-cash');

      final tr2 = aiService.parseOfflineChatTransfer('Pindah 50k dari tunai ke shopee', sampleWallets);
      expect(tr2, isNotNull);
      expect(tr2!.amount, 50000);
      expect(tr2.fromWallet.id, 'w-cash');
      expect(tr2.toWallet.id, 'w-shopee');

      expect(aiService.parseOfflineChatTransfer('Transfer 50rb dari DANA', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransfer('Kirim DANA ke Shopee', sampleWallets), isNull);
      expect(aiService.parseOfflineChatTransfer('Transfer 50rb dari DANA ke Cash', [sampleWallets.first]), isNull);
    });

    test('parseOfflineMonthlyPlans mendukung skema 50/30/20, fallbackBudget, dan nominal spesifik per pos', () {
      final auto503020 = aiService.parseOfflineMonthlyPlans('Buatkan rencana bulanan dari gaji 3jt');
      expect(auto503020, isNotNull);
      expect(auto503020!.length, 3);
      expect(auto503020[0].allocationType, MonthlyPlanType.spend);
      expect(auto503020[0].plannedAmount, 1500000);
      expect(auto503020[1].allocationType, MonthlyPlanType.obligation);
      expect(auto503020[1].plannedAmount, 900000);
      expect(auto503020[2].allocationType, MonthlyPlanType.savingsInvest);
      expect(auto503020[2].plannedAmount, 600000);

      final fallbackUsed = aiService.parseOfflineMonthlyPlans('Atur rencana bulanan', fallbackBudget: 2000000);
      expect(fallbackUsed, isNotNull);
      expect(fallbackUsed![0].plannedAmount, 1000000);

      final custom = aiService.parseOfflineMonthlyPlans(
        'Alokasi bulanan: spend 1jt, tabungan 500rb, cicilan 300rb',
      );
      expect(custom, isNotNull);
      expect(custom!.length, 3);
      expect(custom.map((e) => e.plannedAmount).toList(), [1000000, 500000, 300000]);

      expect(aiService.parseOfflineMonthlyPlans('Halo apa kabar', fallbackBudget: 2000000), isNull);
      expect(aiService.parseOfflineMonthlyPlans('Buatkan rencana bulanan', fallbackBudget: 0), isNull);
    });
  });

  group('AiAgentService Offline Advisor Branches Tests', () {
    test('Saran tabungan ketika belum ada target vs ketika sudah ada target', () async {
      const noGoals = FinancialSnapshot(
        totalWalletBalance: 500000,
        monthlyIncome: 2000000,
        monthlyExpense: 1000000,
        totalSaved: 0,
        totalSavingsTarget: 0,
        expenseByCategory: {},
        wallets: [],
        savingsGoals: [],
      );
      final noGoalReply = await aiService.askAdvisor(
        question: 'Bagaimana target tabungan saya?',
        snapshot: noGoals,
      );
      expect(noGoalReply.text, contains('belum memiliki target tabungan'));
      expect(noGoalReply.text, contains('Rp400.000'));

      final withGoal = FinancialSnapshot(
        totalWalletBalance: 500000,
        monthlyIncome: 2000000,
        monthlyExpense: 1500000,
        totalSaved: 400000,
        totalSavingsTarget: 1000000,
        expenseByCategory: const {},
        wallets: const [],
        savingsGoals: [
          SavingsGoal(
            id: 'g1',
            name: 'Dana Darurat',
            targetAmount: 1000000,
            currentAmount: 400000,
            colorHex: '#D4AF37',
            createdAt: 0,
            updatedAt: 0,
          ),
        ],
      );
      final withGoalReply = await aiService.askAdvisor(
        question: 'Cek progres saving saya',
        snapshot: withGoal,
      );
      expect(withGoalReply.text, contains('40.0%'));
      expect(withGoalReply.text, contains('Rp600.000'));
    });

    test('Ringkasan arus kas offline menangani kondisi sehat, perlu optimasi, defisit, dan belum ada pemasukan', () async {
      Future<String> askDefault(int income, int expense, {Map<String, int> categories = const {}}) async {
        final reply = await aiService.askAdvisor(
          question: 'Ringkasan bulan ini',
          snapshot: FinancialSnapshot(
            totalWalletBalance: 100000,
            monthlyIncome: income,
            monthlyExpense: expense,
            totalSaved: 0,
            totalSavingsTarget: 0,
            expenseByCategory: categories,
            wallets: const [],
            savingsGoals: const [],
          ),
        );
        return reply.text;
      }

      expect(await askDefault(1000000, 500000), contains('Kesehatan Kas Baik'));
      expect(await askDefault(1000000, 900000), contains('Perlu Optimasi'));
      expect(await askDefault(1000000, 1200000), contains('Defisit Arus Kas'));
      expect(await askDefault(0, 100000), contains('Belum ada pemasukan tercatat'));

      final emptyBoros = await aiService.askAdvisor(
        question: 'Kenapa pengeluaran saya boros?',
        snapshot: const FinancialSnapshot(
          totalWalletBalance: 0,
          monthlyIncome: 0,
          monthlyExpense: 0,
          totalSaved: 0,
          totalSavingsTarget: 0,
          expenseByCategory: {},
          wallets: [],
          savingsGoals: [],
        ),
      );
      expect(emptyBoros.text, contains('Belum ada pengeluaran yang tercatat bulan ini'));
    });
  });

  group('AiAgentService Cloud Mocked Gemini & Fallback Tests', () {
    final ambiguousNotif = TransactionNotification(
      packageName: 'com.unknown.app',
      title: 'Info Transaksi',
      text: 'Pembayaran Rp45.000',
      timestamp: DateTime(2026, 12, 18, 10, 0),
    );
    final localAmbiguous = ParsedTransaction(
      status: NotificationParseStatus.ambiguous,
      type: TransactionType.expense,
      amount: 45000,
      rawTitle: ambiguousNotif.title,
      rawText: ambiguousNotif.text,
      timestamp: ambiguousNotif.timestamp,
    );

    test('validateNotification mengembalikan localParsed saat fitur nonaktif atau API Key kosong', () async {
      await settingsRepo.setGeminiApiKey('AIzaKey');
      await settingsRepo.setAiNotifValidationEnabled(false);

      final resDisabled = await aiService.validateNotification(
        notification: ambiguousNotif,
        availableWallets: sampleWallets,
        localParsed: localAmbiguous,
      );
      expect(resDisabled.status, NotificationParseStatus.ambiguous);

      await settingsRepo.setAiNotifValidationEnabled(true);
      await settingsRepo.setGeminiApiKey(null);
      final resNoKey = await aiService.validateNotification(
        notification: ambiguousNotif,
        availableWallets: sampleWallets,
        localParsed: localAmbiguous,
      );
      expect(resNoKey.status, NotificationParseStatus.ambiguous);
    });

    test('validateNotification cloud mampu mengabaikan promo dan menyelesaikan transaksi ambigu', () async {
      await settingsRepo.setGeminiApiKey('AIzaMockKey');

      // Kasus 1: AI mengklasifikasikan sebagai non-transaksi / promo -> ignored
      final promoOverrides = _MockHttpOverrides((uri, body) {
        return (
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'is_transaction': false,
                        'type': 'ignored',
                        'amount': 0,
                        'wallet_name': null,
                        'note': 'Promo voucher',
                      }),
                    }
                  ],
                },
              }
            ],
          }),
        );
      });

      final promoRes = await HttpOverrides.runZoned(
        () => aiService.validateNotification(
          notification: ambiguousNotif,
          availableWallets: sampleWallets,
          localParsed: localAmbiguous,
        ),
        createHttpClient: promoOverrides.createHttpClient,
      );
      expect(promoRes.status, NotificationParseStatus.ignored);

      // Kasus 2: AI menyelesaikan dompet DANA dan tipe top_up -> parsed
      final resolvedOverrides = _MockHttpOverrides((uri, body) {
        return (
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': '```json\n'
                          '{"is_transaction": true, "type": "top_up", "amount": 45000, "wallet_name": "DANA", "note": "Top up terverifikasi"}\n'
                          '```',
                    }
                  ],
                },
              }
            ],
          }),
        );
      });

      final resolvedRes = await HttpOverrides.runZoned(
        () => aiService.validateNotification(
          notification: ambiguousNotif,
          availableWallets: sampleWallets,
          localParsed: localAmbiguous,
        ),
        createHttpClient: resolvedOverrides.createHttpClient,
      );
      expect(resolvedRes.status, NotificationParseStatus.parsed);
      expect(resolvedRes.walletId, 'w-dana');
      expect(resolvedRes.type, TransactionType.topUp);
      expect(resolvedRes.amount, 45000);
      expect(resolvedRes.note, 'Top up terverifikasi');
    });

    test('askAdvisor dan testApiKey memilih endpoint sesuai prefix key serta fallback saat HTTP gagal', () async {
      const snapshot = FinancialSnapshot(
        totalWalletBalance: 500000,
        monthlyIncome: 1000000,
        monthlyExpense: 200000,
        totalSaved: 0,
        totalSavingsTarget: 0,
        expenseByCategory: {},
        wallets: [],
        savingsGoals: [],
      );

      // Key AQ. harus memprioritaskan Vertex AI Express endpoint
      await settingsRepo.setGeminiApiKey('AQ.VertexKey');
      final vertexOverrides = _MockHttpOverrides((uri, body) {
        return (
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'OK dari Vertex AI'}
                  ],
                },
              }
            ],
          }),
        );
      });

      final vertexTestErr = await HttpOverrides.runZoned(
        () => aiService.testApiKey('AQ.VertexKey'),
        createHttpClient: vertexOverrides.createHttpClient,
      );
      expect(vertexTestErr, isNull);
      expect(vertexOverrides.requestedUris.first.host, 'aiplatform.googleapis.com');

      // Key AIza harus memprioritaskan Google AI Studio endpoint dan menangani fallback saat 500
      await settingsRepo.setGeminiApiKey('AIzaStudioKey');
      final failOverrides = _MockHttpOverrides((uri, body) {
        return (
          statusCode: 500,
          body: jsonEncode({
            'error': {'message': 'Server sibuk'},
          }),
        );
      });

      final fallbackReply = await HttpOverrides.runZoned(
        () => aiService.askAdvisor(question: 'Bagaimana kondisi uang saya?', snapshot: snapshot),
        createHttpClient: failOverrides.createHttpClient,
      );
      expect(failOverrides.requestedUris.first.host, 'generativelanguage.googleapis.com');
      expect(fallbackReply.usedCloudAi, false);
      expect(fallbackReply.errorMessage, contains('HTTP 500: Server sibuk'));
      expect(fallbackReply.text, contains('Mode Offline'));
    });
  });
}
