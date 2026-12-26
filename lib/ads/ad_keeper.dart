import 'dart:async';

/// Başarısız yüklemeden sonra ne kadar beklenir: 30 sn, 1 dk, 2 dk, 4 dk, sonra hep 5 dk.
Duration adRetryDelay(int failures) {
  final seconds = 30 * (1 << (failures - 1).clamp(0, 4));
  return Duration(seconds: seconds > 300 ? 300 : seconds);
}

/// Bir tam ekran reklamı gösterilene kadar bellekte saklar.
///
/// Turlar arasında ekran yeniden kurulsa da yüklenmiş reklam kaybolmaz.
/// Yükleme başarısız olursa birkaç kez yeniden denenir.
class AdKeeper<T extends Object> {
  AdKeeper({required this.load, required this.dispose, DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// Reklamı yükler; sonuçta iki geri çağrıdan biri çalışır.
  final void Function(void Function(T ad) onLoaded, void Function() onFailed) load;
  final void Function(T ad) dispose;
  final DateTime Function() _now;

  /// Google'ın geçiş reklamları yaklaşık 1 saat sonra geçersiz olur.
  static const Duration maxAge = Duration(minutes: 55);

  /// Bir tur içinde en fazla bu kadar yeniden denenir; sonraki tur baştan başlar.
  static const int maxRetries = 4;

  T? _ad;
  DateTime? _loadedAt;
  bool _loading = false;
  int _failures = 0;
  Timer? _retryTimer;

  /// Hazır reklam yoksa yükler. Hazır reklam ya da süren yükleme varsa yeni istek göndermez.
  void ensureLoaded() {
    _dropIfExpired();
    if (_ad != null || _loading) return;
    _failures = 0;
    _request();
  }

  /// Hazır reklamı verir (yoksa null). Verilen reklamı kapatmak çağırana aittir.
  T? take() {
    _dropIfExpired();
    final ad = _ad;
    _ad = null;
    return ad;
  }

  void _request() {
    _retryTimer?.cancel();
    _loading = true;
    load((ad) {
      _loading = false;
      _ad = ad;
      _loadedAt = _now();
    }, () {
      _loading = false;
      _failures++;
      if (_failures <= maxRetries) _retryTimer = Timer(adRetryDelay(_failures), _request);
    });
  }

  void _dropIfExpired() {
    final ad = _ad;
    if (ad == null || _now().difference(_loadedAt!) < maxAge) return;
    _ad = null;
    dispose(ad);
  }
}
