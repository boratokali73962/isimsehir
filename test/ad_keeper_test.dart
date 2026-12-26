// Geçiş reklamının turlar arasında saklanması ve yeniden denenmesi.
import 'package:flutter_test/flutter_test.dart';
import 'package:isim_sehir/ads/ad_keeper.dart';

void main() {
  late int requests;
  late List<String> disposed;
  late DateTime clock;
  late void Function(String) succeed;
  late void Function() fail;
  late AdKeeper<String> keeper;

  setUp(() {
    requests = 0;
    disposed = [];
    clock = DateTime(2026);
    keeper = AdKeeper<String>(
      load: (onLoaded, onFailed) { requests++; succeed = onLoaded; fail = onFailed; },
      dispose: disposed.add,
      now: () => clock,
    );
  });

  test('3 turluk oyunda tek istek gider, ilk turun reklamı sonda gösterilir', () {
    keeper.ensureLoaded();
    succeed('reklam');
    keeper.ensureLoaded();
    keeper.ensureLoaded();
    expect(requests, 1);
    expect(keeper.take(), 'reklam');
    expect(keeper.take(), isNull);
    expect(disposed, isEmpty);
  });

  test('yükleme sürerken ikinci istek gönderilmez', () {
    keeper.ensureLoaded();
    keeper.ensureLoaded();
    expect(requests, 1);
  });

  testWidgets('başarısız yükleme yeniden denenir', (tester) async {
    keeper.ensureLoaded();
    fail();
    await tester.pump(const Duration(seconds: 29));
    expect(requests, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(requests, 2);
    succeed('reklam');
    await tester.pump(const Duration(minutes: 10));
    expect(requests, 2);
    expect(keeper.take(), 'reklam');
  });

  testWidgets('denemeler sınırlıdır, yeni tur baştan başlatır', (tester) async {
    keeper.ensureLoaded();
    for (var i = 0; i < 10; i++) {
      fail();
      await tester.pump(const Duration(minutes: 5));
      if (requests > AdKeeper.maxRetries) break;
    }
    fail();
    await tester.pump(const Duration(hours: 1));
    expect(requests, 1 + AdKeeper.maxRetries);
    keeper.ensureLoaded();
    expect(requests, 2 + AdKeeper.maxRetries);
  });

  testWidgets('yeni tur, bekleyen denemeyi iptal edip hemen yükler', (tester) async {
    keeper.ensureLoaded();
    fail();
    keeper.ensureLoaded();
    expect(requests, 2);
    await tester.pump(const Duration(minutes: 5));
    expect(requests, 2);
  });

  test('süresi geçmiş reklam gösterilmez, yenisi yüklenir', () {
    keeper.ensureLoaded();
    succeed('eski');
    clock = clock.add(AdKeeper.maxAge);
    expect(keeper.take(), isNull);
    expect(disposed, ['eski']);
    keeper.ensureLoaded();
    expect(requests, 2);
  });

  test('bekleme süreleri 30 sn ile başlar, 5 dakikayı geçmez', () {
    expect([for (var i = 1; i <= 7; i++) adRetryDelay(i).inSeconds], [30, 60, 120, 240, 300, 300, 300]);
  });
}
