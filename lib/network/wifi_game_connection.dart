import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';

import 'game_connection.dart';

/// Aynı Wi-Fi ağındaki (ya da bir telefonun hotspot'una bağlı) telefonlar arasında bağlantı.
/// Android ve iPhone birlikte oynayabilir. İnternet gerekmez.
///
/// Nasıl çalışır:
/// * Oda kuran telefon bir TCP sunucusu açar ve ağa Bonjour ile "burada oda var" duyurusu yapar.
/// * Arayan telefonlar duyuruyu görür, seçilen odaya TCP ile bağlanır ve adını gönderir.
/// * Oda sahibi kabul ederse oyun mesajları satır satır JSON olarak gider.
/// * Her iki taraf da düzenli "ping" gönderir. Bir süre ses gelmezse bağlantı kopmuş sayılır.
class WifiGameConnection implements GameConnection {
  WifiGameConnection({RoomFinder? finder}) : _finder = finder ?? BonjourRoomFinder();

  final RoomFinder _finder;

  static const Duration _pingEvery = Duration(seconds: 4);
  static const Duration _silenceLimit = Duration(seconds: 15);
  static const Duration _connectTimeout = Duration(seconds: 6);

  ServerSocket? _server;
  int _nextClientNo = 1;
  final Map<String, _Peer> _peers = {};
  final Map<String, FoundRoom> _rooms = {};
  Timer? _pingTimer;

  @override
  Future<bool> startHosting({
    required String localName,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  }) async {
    try {
      await _server?.close();
      _server = await _bindServer();
      _server!.listen((socket) {
        final id = 'c${_nextClientNo++}';
        final peer = _Peer(id, socket,
            onConnectionRequest: onConnectionRequest,
            onConnectionResult: onConnectionResult,
            onDisconnected: onDisconnected,
            isHostSide: true);
        _peers[id] = peer;
        _listen(peer);
      }, onError: (e) => debugPrint("Sunucu hatası: $e"));
      final roomId = 'isimsehir-${Random().nextInt(0x7fffffff).toRadixString(36)}';
      await _finder.announce(roomId: roomId, name: localName, port: _server!.port);
      _startPings();
      return true;
    } catch (e) {
      debugPrint("Oda kurulamadı: $e");
      await _server?.close();
      _server = null;
      return false;
    }
  }

  Future<ServerSocket> _bindServer() async {
    try {
      // IPv4 ve IPv6 bağlantılarını birlikte kabul et
      return await ServerSocket.bind(InternetAddress.anyIPv6, 0, v6Only: false);
    } catch (_) {
      return await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    }
  }

  @override
  Future<bool> startDiscovery({
    required String localName,
    required void Function(String endpointId, String endpointName) onFound,
    required void Function(String endpointId) onLost,
  }) async {
    try {
      await _finder.find(
        onFound: (room) {
          _rooms[room.id] = room;
          onFound(room.id, room.name);
        },
        onLost: (roomId) {
          _rooms.remove(roomId);
          onLost(roomId);
        },
      );
      return true;
    } catch (e) {
      debugPrint("Oda araması başlatılamadı: $e");
      return false;
    }
  }

  @override
  Future<void> requestConnection({
    required String localName,
    required String endpointId,
    required void Function(String endpointId, String endpointName) onConnectionRequest,
    required void Function(String endpointId, ConnResult result) onConnectionResult,
    required void Function(String endpointId) onDisconnected,
  }) async {
    final room = _rooms[endpointId];
    if (room == null) {
      onConnectionResult(endpointId, ConnResult.error);
      return;
    }
    // Önce IPv4 adresleri dene (bazı ağlarda IPv6 çalışmaz)
    final addresses = [...room.addresses]..sort((a, b) => (a.contains(':') ? 1 : 0) - (b.contains(':') ? 1 : 0));
    Socket? socket;
    for (final a in addresses) {
      try {
        socket = await Socket.connect(a, room.port, timeout: _connectTimeout);
        break;
      } catch (e) {
        debugPrint("$a adresine bağlanılamadı: $e");
      }
    }
    if (socket == null) {
      onConnectionResult(endpointId, ConnResult.error);
      return;
    }
    await _peers.remove(endpointId)?.close();
    final peer = _Peer(endpointId, socket,
        onConnectionRequest: onConnectionRequest,
        onConnectionResult: onConnectionResult,
        onDisconnected: onDisconnected,
        isHostSide: false);
    _peers[endpointId] = peer;
    _listen(peer);
    _write(peer, {'t': 'hello', 'n': localName});
    _startPings();
    // Nearby'deki gibi: katılan taraf da isteği "kabul eder" (main.dart burada accept çağırır)
    onConnectionRequest(endpointId, room.name);
  }

  @override
  Future<void> accept(String endpointId, {required void Function(String endpointId, Map<String, dynamic> data) onMessage}) async {
    final peer = _peers[endpointId];
    if (peer == null) return;
    peer.onMessage = onMessage;
    for (final m in peer.waiting) {
      onMessage(endpointId, m);
    }
    peer.waiting.clear();
    if (peer.isHostSide) {
      _write(peer, {'t': 'ok'});
      // main.dart oyuncuyu listeye accept() çağrısından hemen sonra ekler; sonucu ondan sonra bildir
      await Future<void>.delayed(Duration.zero);
      peer.markConnected();
    } else {
      peer.acceptedByMe = true;
      if (peer.acceptedByHost) peer.markConnected();
    }
  }

  @override
  Future<void> reject(String endpointId) async {
    final peer = _peers.remove(endpointId);
    if (peer == null) return;
    _write(peer, {'t': 'no'});
    await peer.close();
  }

  @override
  Future<void> send(String endpointId, Map<String, dynamic> data) async {
    final peer = _peers[endpointId];
    if (peer == null || !peer.connected) return;
    _write(peer, {'t': 'm', 'd': {...data, 'v': kProtocolVersion}});
  }

  @override
  Future<void> stopAll() async {
    _pingTimer?.cancel();
    _pingTimer = null;
    try {
      await _finder.stop();
    } catch (e) {
      debugPrint("Duyuru/arama durdurulamadı: $e");
    }
    for (final p in _peers.values.toList()) {
      await p.close();
    }
    _peers.clear();
    _rooms.clear();
    await _server?.close();
    _server = null;
  }

  // ---- iç işler ----

  void _write(_Peer peer, Map<String, dynamic> msg) {
    try {
      peer.socket.write('${jsonEncode(msg)}\n');
    } catch (e) {
      debugPrint("Gönderim hatası (${peer.id}): $e");
    }
  }

  void _listen(_Peer peer) {
    peer.subscription = utf8.decoder
        .bind(peer.socket)
        .transform(const LineSplitter())
        .listen((line) => _onLine(peer, line), onDone: () => _lost(peer), onError: (_) => _lost(peer), cancelOnError: true);
  }

  void _onLine(_Peer peer, String line) {
    peer.lastHeard = DateTime.now();
    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (e) {
      debugPrint("Gelen veri bozuk: $e");
      return;
    }
    switch (msg['t']) {
      case 'hello': // oda sahibi tarafı: biri katılmak istiyor
        if (peer.isHostSide && !peer.helloReceived && msg['n'] is String) {
          peer.helloReceived = true;
          peer.onConnectionRequest(peer.id, msg['n'] as String);
        }
      case 'ok': // katılan tarafı: oda sahibi kabul etti
        peer.acceptedByHost = true;
        if (peer.acceptedByMe) peer.markConnected();
      case 'no': // katılan tarafı: oda sahibi reddetti
        _peers.remove(peer.id);
        peer.closing = true;
        peer.onConnectionResult(peer.id, ConnResult.rejected);
        peer.close();
      case 'm':
        final d = msg['d'];
        if (d is! Map<String, dynamic>) return;
        if (peer.onMessage != null) {
          peer.onMessage!(peer.id, d);
        } else {
          peer.waiting.add(d);
        }
      default: // 'p' (ping) ya da bilinmeyen: sadece "hâlâ burada" demek
        break;
    }
  }

  void _lost(_Peer peer) {
    if (_peers[peer.id] == peer) _peers.remove(peer.id);
    if (peer.closing) return;
    peer.closing = true;
    peer.close();
    if (peer.connected) {
      peer.onDisconnected(peer.id);
    } else if (!peer.isHostSide) {
      peer.onConnectionResult(peer.id, ConnResult.error);
    }
  }

  void _startPings() {
    _pingTimer ??= Timer.periodic(_pingEvery, (_) {
      final now = DateTime.now();
      for (final p in _peers.values.toList()) {
        if (now.difference(p.lastHeard) > _silenceLimit) {
          debugPrint("${p.id} cevap vermiyor, bağlantı kopmuş sayılıyor");
          _lost(p);
        } else {
          _write(p, {'t': 'p'});
        }
      }
    });
  }
}

class _Peer {
  _Peer(this.id, this.socket,
      {required this.onConnectionRequest,
      required this.onConnectionResult,
      required this.onDisconnected,
      required this.isHostSide});

  final String id;
  final Socket socket;
  final bool isHostSide;
  final void Function(String endpointId, String endpointName) onConnectionRequest;
  final void Function(String endpointId, ConnResult result) onConnectionResult;
  final void Function(String endpointId) onDisconnected;

  StreamSubscription<String>? subscription;
  void Function(String endpointId, Map<String, dynamic> data)? onMessage;
  final List<Map<String, dynamic>> waiting = [];
  DateTime lastHeard = DateTime.now();
  bool helloReceived = false;
  bool acceptedByHost = false;
  bool acceptedByMe = false;
  bool connected = false;
  bool closing = false;

  void markConnected() {
    if (connected || closing) return;
    connected = true;
    onConnectionResult(id, ConnResult.connected);
  }

  Future<void> close() async {
    closing = true;
    await subscription?.cancel();
    try {
      await socket.flush();
    } catch (_) {}
    socket.destroy();
  }
}

/// Ağda bulunan bir oda.
class FoundRoom {
  const FoundRoom({required this.id, required this.name, required this.addresses, required this.port});
  final String id;
  final String name;
  final List<String> addresses;
  final int port;
}

/// Odaları ağda duyuran ve bulan parça. Testlerde sahtesi kullanılabilir.
abstract class RoomFinder {
  Future<void> announce({required String roomId, required String name, required int port});
  Future<void> find({required void Function(FoundRoom room) onFound, required void Function(String roomId) onLost});
  Future<void> stop();
}

/// Bonjour / mDNS ile oda duyurusu ve araması (iOS: Bonjour, Android: NSD).
class BonjourRoomFinder implements RoomFinder {
  /// iOS Info.plist'teki NSBonjourServices listesinde de aynı tip yazılı olmalı.
  static const String serviceType = '_isimsehir._tcp';

  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _sub;

  @override
  Future<void> announce({required String roomId, required String name, required int port}) async {
    await _broadcast?.stop();
    final b = BonsoirBroadcast(
      service: BonsoirService(name: roomId, type: serviceType, port: port, attributes: {'n': name, 'pv': '$kProtocolVersion'}),
    );
    _broadcast = b;
    await b.initialize();
    await b.start();
  }

  @override
  Future<void> find({required void Function(FoundRoom room) onFound, required void Function(String roomId) onLost}) async {
    await _sub?.cancel();
    await _discovery?.stop();
    final d = BonsoirDiscovery(type: serviceType);
    _discovery = d;
    await d.initialize();
    _sub = d.eventStream!.listen((event) {
      switch (event) {
        case BonsoirDiscoveryServiceFoundEvent():
          event.service.resolve(d.serviceResolver);
        case BonsoirDiscoveryServiceResolvedEvent():
          final s = event.service;
          final name = s.attributes['n'];
          if (name == null || s.hostAddresses.isEmpty) return;
          onFound(FoundRoom(id: s.name, name: name, addresses: s.hostAddresses, port: s.port));
        case BonsoirDiscoveryServiceLostEvent():
          onLost(event.service.name);
        default:
          break;
      }
    });
    await d.start();
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await _discovery?.stop();
    _discovery = null;
    await _broadcast?.stop();
    _broadcast = null;
  }
}
