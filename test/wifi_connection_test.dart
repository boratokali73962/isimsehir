// Wi-Fi bağlantısının telefonsuz testi: aynı bilgisayarda bir oda sahibi ve oyuncular.
// Bonjour yerine sahte bir oda bulucu kullanılır; gerçek TCP bağlantıları kurulur.
import 'package:flutter_test/flutter_test.dart';
import 'package:isim_sehir/network/game_connection.dart';
import 'package:isim_sehir/network/wifi_game_connection.dart';

/// Herkesin paylaştığı sahte "ağ": duyurulan odalar burada durur.
class FakeNetwork {
  final Map<String, FoundRoom> rooms = {};
  final List<void Function(FoundRoom)> listeners = [];
}

class FakeFinder implements RoomFinder {
  FakeFinder(this.net);
  final FakeNetwork net;
  String? myRoom;

  @override
  Future<void> announce({required String roomId, required String name, required int port}) async {
    myRoom = roomId;
    final r = FoundRoom(id: roomId, name: name, addresses: const ['::1', '127.0.0.1'], port: port);
    net.rooms[roomId] = r;
    for (final l in net.listeners) {
      l(r);
    }
  }

  @override
  Future<void> find({required void Function(FoundRoom room) onFound, required void Function(String roomId) onLost}) async {
    net.listeners.add(onFound);
    net.rooms.values.forEach(onFound);
  }

  @override
  Future<void> stop() async {
    if (myRoom != null) net.rooms.remove(myRoom);
  }
}

/// main.dart'taki lobi mantığının sade hali: bir telefon.
class Phone {
  Phone(this.name, FakeNetwork net) : conn = WifiGameConnection(finder: FakeFinder(net));
  final String name;
  final WifiGameConnection conn;
  final Map<String, String> found = {};
  final List<String> requests = [];
  final List<String> results = [];
  final List<String> disconnected = [];
  final List<Map<String, dynamic>> inbox = [];
  bool rejectAll = false;
  String? hostId;

  void _onConn(String id, String n) {
    requests.add(n);
    if (rejectAll) {
      conn.reject(id);
      return;
    }
    hostId ??= id;
    conn.accept(id, onMessage: (from, d) => inbox.add({'from': from, ...d}));
  }

  Future<bool> host() => conn.startHosting(
        localName: name,
        onConnectionRequest: _onConn,
        onConnectionResult: (id, r) => results.add('$id:${r.name}'),
        onDisconnected: disconnected.add,
      );

  Future<bool> search() => conn.startDiscovery(localName: name, onFound: (id, n) => found[id] = n, onLost: found.remove);

  Future<void> join(String roomId) => conn.requestConnection(
        localName: name,
        endpointId: roomId,
        onConnectionRequest: _onConn,
        onConnectionResult: (id, r) => results.add('$id:${r.name}'),
        onDisconnected: disconnected.add,
      );
}

Future<void> waitFor(bool Function() cond, [String what = '']) async {
  for (var i = 0; i < 200; i++) {
    if (cond()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('Beklenen olmadı: $what');
}

void main() {
  test('oda kurulur, oyuncular bulur, katılır ve mesajlaşır', () async {
    final net = FakeNetwork();
    final host = Phone('Ali|1|ali|1', net);
    final p1 = Phone('Ayşe 😊|2|ayse|1', net);
    final p2 = Phone('Can|3|can|1', net);

    await p1.search();
    expect(await host.host(), isTrue);
    await p2.search();
    expect(p1.found.values, ['Ali|1|ali|1']);
    expect(p2.found.values, ['Ali|1|ali|1']);
    final roomId = p1.found.keys.single;

    await p1.join(roomId);
    await p2.join(roomId);
    await waitFor(() => host.results.length == 2 && p1.results.isNotEmpty && p2.results.isNotEmpty, 'bağlantılar');
    expect(host.requests, unorderedEquals(['Ayşe 😊|2|ayse|1', 'Can|3|can|1']));
    expect(host.results, everyElement(endsWith(':connected')));
    expect(p1.results, ['$roomId:connected']);

    // oda sahibinden herkese, Türkçe karakterli mesaj
    for (final id in ['c1', 'c2']) {
      await host.conn.send(id, {'action': 'START_GAME', 'letter': 'Ş', 'categories': ['İsim', 'Şehir']});
    }
    await waitFor(() => p1.inbox.isNotEmpty && p2.inbox.isNotEmpty, 'oyunculara mesaj');
    expect(p1.inbox.single['letter'], 'Ş');
    expect(p1.inbox.single['v'], kProtocolVersion);
    expect(p1.inbox.single['from'], roomId);

    // oyuncudan oda sahibine
    await p2.conn.send(roomId, {'action': 'SUBMIT_ANSWERS', 'answers': {'İsim': 'Şule'}});
    await waitFor(() => host.inbox.isNotEmpty, 'oda sahibine mesaj');
    expect(host.inbox.single['answers'], {'İsim': 'Şule'});

    // oyuncu çıkınca oda sahibi haber alır
    await p1.conn.stopAll();
    await waitFor(() => host.disconnected.length == 1, 'kopma bildirimi');
    expect(p1.disconnected, isEmpty, reason: 'kendi isteğiyle çıkan tarafa kopma bildirilmez');

    // oda sahibi kapatınca kalan oyuncu haber alır
    await host.conn.stopAll();
    await waitFor(() => p2.disconnected.length == 1, 'oda kapandı bildirimi');
    expect(p2.disconnected.single, roomId);
    await p2.conn.stopAll();
  });

  test('oda sahibi reddederse oyuncu "rejected" alır', () async {
    final net = FakeNetwork();
    final host = Phone('Ali|1|ali|1', net)..rejectAll = true;
    final p1 = Phone('Eski|2|eski|0', net);
    await host.host();
    await p1.search();
    await p1.join(p1.found.keys.single);
    await waitFor(() => p1.results.isNotEmpty, 'ret sonucu');
    expect(p1.results.single, endsWith(':rejected'));
    expect(p1.disconnected, isEmpty);
    await host.conn.stopAll();
    await p1.conn.stopAll();
  });

  test('oda bulunamazsa ya da kapalıysa hata döner', () async {
    final net = FakeNetwork();
    final host = Phone('Ali|1|ali|1', net);
    final p1 = Phone('Can|3|can|1', net);
    await p1.join('yok');
    expect(p1.results.single, 'yok:error');
    await host.host();
    await p1.search();
    final roomId = p1.found.keys.single;
    await host.conn.stopAll(); // oda kapandı ama oyuncunun listesinde hâlâ duruyor
    await p1.join(roomId);
    await waitFor(() => p1.results.length == 2, 'ikinci hata');
    expect(p1.results.last, '$roomId:error');
  });
}
