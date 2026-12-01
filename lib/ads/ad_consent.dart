import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Reklam izni (GDPR / AB) yönetimi. Google'ın onay aracı UMP kullanılır.
///
/// Akış: Açılışta [gatherConsent] çağrılır. Gerekli ülkelerde Google'ın izin penceresi gösterilir.
/// İzin süreci tamamlanınca reklam servisi başlatılır ve [canShowAds] true olur.
/// Not: Pencerenin çıkması için AdMob panelinde "Privacy & messaging > GDPR" mesajı yayınlanmış olmalı.
class AdConsent {
  AdConsent._();

  static bool _adsInitialized = false;

  /// Reklam yüklenebilir mi? (izin süreci tamamlandı ve reklam servisi başladı)
  static final ValueNotifier<bool> canShowAds = ValueNotifier(false);

  /// Kullanıcıya "Gizlilik ayarları" butonu gösterilmeli mi? (AB'de zorunlu)
  static final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  /// Açılışta bir kez çağrılır. İnternet yoksa sessizce geçer (oyun çevrimdışı da oynanabilir).
  static Future<void> gatherConsent() async {
    // Önceki oturumdan izin varsa reklamları hemen başlat
    await _initAdsIfAllowed();
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((FormError? e) {
          if (e != null) debugPrint("İzin penceresi hatası: ${e.message}");
        });
        if (!done.isCompleted) done.complete();
      },
      (FormError e) {
        debugPrint("İzin bilgisi alınamadı: ${e.message}");
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    await _initAdsIfAllowed();
  }

  /// "Gizlilik ayarları" butonuna basılınca: kullanıcı reklam iznini değiştirebilir.
  static Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((FormError? e) {
      if (e != null) debugPrint("Gizlilik ayarları hatası: ${e.message}");
    });
    await _initAdsIfAllowed();
  }

  static Future<void> _initAdsIfAllowed() async {
    try {
      privacyOptionsRequired.value = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      if (await ConsentInformation.instance.canRequestAds()) {
        if (!_adsInitialized) {
          _adsInitialized = true;
          await MobileAds.instance.initialize();
        }
        canShowAds.value = true;
      }
    } catch (e) {
      debugPrint("Reklam izni kontrol edilemedi: $e");
    }
  }
}
