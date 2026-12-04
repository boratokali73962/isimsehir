import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';

import 'wifi_game_connection.dart';

/// Oyun mesajlarının biçim sürümü.
/// Mesajların yapısı (alan adları, akış) değişirse bu sayıyı 1 artır.
/// Farklı sürümdeki oyuncular birbirine bağlanamaz ve "güncelle" uyarısı görür.
const int kProtocolVersion = 1;

/// Bir bağlantı denemesinin sonucu.
enum ConnResult { connected, rejected, error }

/// Bağlantı katmanı. Oyun ekranları sadece bu arayüzü kullanır,
/// hangi teknolojiyle (Nearby, Wi-Fi, ...) bağlanıldığını bilmez.
///
/// [WifiGameConnection]: aynı Wi-Fi ağı / hotspot üzerinden, Android ve iPhone birlikte (internet gerekmez).
/// [NearbyGameConnection]: Bluetooth + Wi-Fi Direct, sadece Android (1.0 sürümü bunu kullanıyordu).
abstract class GameConnection {
  /// Oda kurar ve başkalarının bulabilmesi için yayın yapar.
  Future<bool> startHosting({
    required String localName,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  });

  /// Yakındaki odaları arar.
  Future<bool> startDiscovery({
    required String localName,
    required void Function(String endpointId, String endpointName) onFound,
    required void Function(String endpointId) onLost,
  });

  /// Bulunan bir odaya katılma isteği gönderir.
  Future<void> requestConnection({
    required String localName,
    required String endpointId,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  });

  /// Bağlantıyı kabul eder. Gelen her mesaj çözülmüş JSON olarak [onMessage]'a gelir.
  Future<void> accept(String endpointId, {required void Function(String endpointId, Map<String, dynamic> data) onMessage});

  /// Bağlantı isteğini reddeder.
  Future<void> reject(String endpointId);

  /// Mesaj gönderir. Mesaja otomatik olarak sürüm bilgisi (`v`) eklenir. Hata olursa sessizce yok sayılır.
  Future<void> send(String endpointId, Map<String, dynamic> data);

  /// Yayını, aramayı ve tüm bağlantıları durdurur.
  Future<void> stopAll();
}

/// Uygulamanın kullandığı bağlantı. Android ve iPhone birlikte oynayabilsin diye her iki platformda Wi-Fi.
GameConnection gameConnection = WifiGameConnection();

/// Google Nearby Connections ile bağlantı (sadece Android).
class NearbyGameConnection implements GameConnection {
  static const String _serviceId = "com.seyma.isimsehir"; // değiştirilirse eski sürümlerle bağlantı kopar
  static const Strategy _strategy = Strategy.P2P_STAR;

  ConnResult _map(Status s) => s == Status.CONNECTED ? ConnResult.connected : (s == Status.REJECTED ? ConnResult.rejected : ConnResult.error);

  @override
  Future<bool> startHosting({
    required String localName,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  }) {
    return Nearby().startAdvertising(
      localName,
      _strategy,
      onConnectionInitiated: (id, info) => onConnectionRequest(id, info.endpointName),
      onConnectionResult: (id, status) => onConnectionResult(id, _map(status)),
      onDisconnected: onDisconnected,
      serviceId: _serviceId,
    );
  }

  @override
  Future<bool> startDiscovery({
    required String localName,
    required void Function(String endpointId, String endpointName) onFound,
    required void Function(String endpointId) onLost,
  }) {
    return Nearby().startDiscovery(
      localName,
      _strategy,
      onEndpointFound: (id, name, serviceId) => onFound(id, name),
      onEndpointLost: (id) { if (id != null) onLost(id); },
      serviceId: _serviceId,
    );
  }

  @override
  Future<void> requestConnection({
    required String localName,
    required String endpointId,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  }) async {
    await Nearby().requestConnection(
      localName,
      endpointId,
      onConnectionInitiated: (id, info) => onConnectionRequest(id, info.endpointName),
      onConnectionResult: (id, status) => onConnectionResult(id, _map(status)),
      onDisconnected: onDisconnected,
    );
  }

  @override
  Future<void> accept(String endpointId, {required void Function(String endpointId, Map<String, dynamic> data) onMessage}) async {
    await Nearby().acceptConnection(endpointId, onPayLoadRecieved: (id, p) {
      if (p.type != PayloadType.BYTES || p.bytes == null) return;
      try {
        final decoded = jsonDecode(utf8.decode(p.bytes!));
        if (decoded is Map<String, dynamic>) onMessage(id, decoded);
      } catch (e) {
        debugPrint("Gelen veri bozuk: $e");
      }
    });
  }

  @override
  Future<void> reject(String endpointId) async {
    await Nearby().rejectConnection(endpointId);
  }

  @override
  Future<void> send(String endpointId, Map<String, dynamic> data) async {
    try {
      final jsonMsg = jsonEncode({...data, 'v': kProtocolVersion});
      await Nearby().sendBytesPayload(endpointId, Uint8List.fromList(utf8.encode(jsonMsg)));
    } catch (e) {
      debugPrint("Gönderim hatası ($endpointId): $e");
    }
  }

  @override
  Future<void> stopAll() async {
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();
  }
}
