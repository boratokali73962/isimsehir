import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'network/game_connection.dart';
import 'ads/ad_consent.dart';
import 'ads/ad_keeper.dart';
import 'game/scoring.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:async';
import 'dart:math';
import 'dart:io';
import 'dart:ui';
import 'package:confetti/confetti.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

// AdMob reklam birimleri. Geliştirirken (debug) Google'ın test reklamları,
// Play Store sürümünde (release) gerçek reklamlar gösterilir.
// Kendi gerçek reklamına tıklamak AdMob hesabının askıya alınmasına yol açabilir.
const String kBannerAdUnitId = kDebugMode
    ? 'ca-app-pub-3940256099942544/6300978111' // Google test banner
    : 'ca-app-pub-4717589894933048/9886680911';
const String kInterstitialAdUnitId = kDebugMode
    ? 'ca-app-pub-3940256099942544/1033173712' // Google test geçiş reklamı
    : 'ca-app-pub-4717589894933048/2008190894';

// Geçiş reklamı tur ekranının dışında saklanır: ilk turda yüklenen reklam oyun sonuna kadar kaybolmaz.
final AdKeeper<InterstitialAd> _gameInterstitial = AdKeeper(
  load: (onLoaded, onFailed) => InterstitialAd.load(
    adUnitId: kInterstitialAdUnitId,
    request: const AdRequest(),
    adLoadCallback: InterstitialAdLoadCallback(
      onAdLoaded: onLoaded,
      onAdFailedToLoad: (error) {
        debugPrint('Geçiş reklamı yüklenemedi: $error');
        onFailed();
      },
    ),
  ),
  dispose: (ad) => ad.dispose(),
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  // Uygulamaya özel rastgele oyuncu kimliği. Telefonun gerçek kimliği (ANDROID_ID) artık paylaşılmıyor.
  String? playerUid = prefs.getString('player_uid');
  if (playerUid == null) {
    playerUid = _randomPlayerId();
    await prefs.setString('player_uid', playerUid);
    await prefs.remove('unique_device_id'); // eski, ANDROID_ID tabanlı kimliği sil
  }
  runApp(MyApp(deviceId: playerUid));
}

// Oyundan başka hiçbir şeyle bağlantısı olmayan rastgele kimlik üretir (ör. P-8f3k2a9x...).
String _randomPlayerId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final r = Random.secure();
  return 'P-${List.generate(16, (_) => chars[r.nextInt(chars.length)]).join()}';
}

class MyApp extends StatelessWidget {
  final String deviceId;
  const MyApp({super.key, required this.deviceId});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İsim Şehir',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFFDAA520),
        scaffoldBackgroundColor: const Color(0xFF1A2B1E),
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFDAA520),
          primary: const Color(0xFFDAA520),
          secondary: const Color(0xFF5C6B3C),
          surface: const Color(0xFF1A2B1E),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: SplashScreen(deviceId: deviceId),
    );
  }
}

class SplashScreen extends StatefulWidget {
  final String deviceId;
  const SplashScreen({super.key, required this.deviceId});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await AdConsent.gatherConsent(); // AB'de reklam izni (GDPR), sonra reklam servisi başlar
    await _requestPermissionsAtStartup();
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      Navigator.pushReplacement(
        context, 
        MaterialPageRoute(builder: (c) => MainMenuPage(deviceId: widget.deviceId))
      );
    }
  }

  Future<void> _requestPermissionsAtStartup() async {
    List<Permission> permissions = [
      Permission.location,
      Permission.locationWhenInUse,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
    ];
    if (Platform.isAndroid) {
      permissions.add(Permission.nearbyWifiDevices);
    }
    await permissions.request();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.3),
                radius: 1.3,
                colors: [
                  Color(0xFF334B2D),
                  Color(0xFF1A2B1E),
                  Color(0xFF0D140F),
                ],
              ),
            ),
          ),
          for (int i = 0; i < 20; i++) const _Firefly(),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFDAA520).withValues(alpha: 0.3),
                        blurRadius: 100,
                        spreadRadius: 30,
                      )
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/app icon.jpg',
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => 
                        const Icon(Icons.auto_awesome, size: 100, color: Color(0xFFDAA520)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Image.asset(
                  'assets/images/app icon.jpg',
                  width: 200,
                  height: 100,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => 
                    const Icon(Icons.auto_awesome, size: 50, color: Color(0xFFDAA520)),
                ),
                const SizedBox(height: 15),
                Text(
                  "GİZEMLİ ORMANDA KELİME SAVAŞI",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFFE6F0E0).withValues(alpha: 0.7),
                    letterSpacing: 5,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
                ),
                const SizedBox(height: 80),
                SizedBox(
                  width: 40,
                  height: 2,
                  child: LinearProgressIndicator(
                    backgroundColor: Colors.white10,
                    valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFFDAA520).withValues(alpha: 0.6)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum LobbyTheme { classic, neon, nature, ocean }

class LobbyThemeData {
  final BoxDecoration decoration;
  final Color primary;
  final String name;
  LobbyThemeData({required this.decoration, required this.primary, required this.name});
}

final Map<LobbyTheme, LobbyThemeData> lobbyThemes = {
  LobbyTheme.classic: LobbyThemeData(
    name: "Derin Orman",
    primary: const Color(0xFFDAA520),
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.center,
        radius: 1.2,
        colors: [Color(0xFF334B2D), Color(0xFF1A2B1E), Color(0xFF0D140F)],
      ),
    ),
  ),
  LobbyTheme.neon: LobbyThemeData(
    name: "Gümüş Göl",
    primary: const Color(0xFF00BFFF),
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.center,
        radius: 1.2,
        colors: [Color(0xFF003366), Color(0xFF001A33), Color(0xFF000D1A)],
      ),
    ),
  ),
  LobbyTheme.nature: LobbyThemeData(
    name: "Gün Batımı",
    primary: const Color(0xFFFF8C00),
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.center,
        radius: 1.2,
        colors: [Color(0xFF8B4513), Color(0xFF4B2E1A), Color(0xFF2A1B0E)],
      ),
    ),
  ),
  LobbyTheme.ocean: LobbyThemeData(
    name: "Zümrüt Mağara",
    primary: const Color(0xFF00FA9A),
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment.center,
        radius: 1.2,
        colors: [Color(0xFF004D40), Color(0xFF002E26), Color(0xFF001A15)],
      ),
    ),
  ),
};

final List<Map<String, dynamic>> avatarList = [
  {'icon': Icons.face_retouching_natural, 'color': Colors.blue, 'label': 'Akıllı'},
  {'icon': Icons.face, 'color': Colors.green, 'label': 'Şapşik'},
  {'icon': Icons.sentiment_dissatisfied, 'color': Colors.blueGrey, 'label': 'Üzgün'},
  {'icon': Icons.mood_bad, 'color': Colors.red, 'label': 'Sinirli'},
  {'icon': Icons.sentiment_very_satisfied, 'color': Colors.orange, 'label': 'Mutlu'},
  {'icon': Icons.sentiment_very_dissatisfied, 'color': Colors.indigo, 'label': 'Ağlak'},
];

class MainMenuPage extends StatefulWidget {
  final String deviceId;
  const MainMenuPage({super.key, required this.deviceId});
  @override
  State<MainMenuPage> createState() => _MainMenuPageState();
}

class _MainMenuPageState extends State<MainMenuPage> with WidgetsBindingObserver {
  final StreamController<Map<String, dynamic>> _globalMsgStream = StreamController.broadcast();
  
  late String playerId; 
  String playerName = "Oyuncu";
  String currentSelectedLetter = "A";
  
  int selectedAvatarIndex = 0, selectedMinutes = 2, selectedRounds = 3, globalTotalScore = 0;
  LobbyTheme currentTheme = LobbyTheme.classic;
  bool isAdvertising = false, isDiscovering = false, isHost = false;
  bool _bannerLoaded = false; // reklam yüklenmeden ekranda gösterilmez
  BannerAd? _bannerAd; // Banner değişkeni eklendi
  Timer? _bannerRetry; // yüklenemeyen banner'ı yeniden dener
  int _bannerFailures = 0;
  String? hostId;
  Map<String, String> discoveredDevices = {};
  Map<String, Map<String, String>> connectedPlayers = {};
  Map<String, Map<String, String>> disconnectedPlayers = {}; // Kopan oyuncuları sakla
  Map<String, int> totalScores = {};
  int botCount = 0;
  final TextEditingController _nameCtrl = TextEditingController(); // isim kutusu (bir kez olusturulur)
  Timer? _saveDebounce; // yazma bitince tek seferde kaydetmek icin
  List<String> categories = ["İsim", "Şehir", "Hayvan", "Bitki", "Eşya", "Ülke", "Yemek", "Renk", "Ünlü", "İş/Meslek"];
  final List<String> defaultCats = ["İsim", "Şehir", "Hayvan", "Bitki", "Eşya", "Ülke", "Yemek", "Renk", "Ünlü", "İş/Meslek"];
  
  final List<String> botNames = ["RobotCan", "SanalZeka", "TurboBot", "KelimeBükücü", "DemirParmak", "BitBora", "KodKafa", "SiberSeda"];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Reklam izni verildiyse banner'ı yükle (izin sonradan verilirse dinleyici yükler)
    AdConsent.canShowAds.addListener(_onAdsAllowed);
    _onAdsAllowed();
    playerId = widget.deviceId; 
    totalScores[playerId] = 0;
    _loadUserData(); 
    _loadGlobalScore();
    _genLetter(); 
    _requestAllPermissions(); 
  }

  Future<void> _requestAllPermissions() async {
    await [
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.nearbyWifiDevices,
    ].request();
  }

  void _loadGlobalScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => globalTotalScore = prefs.getInt('global_total_score') ?? 0);
  }

  void _onAdsAllowed() {
    if (AdConsent.canShowAds.value && _bannerAd == null && mounted) _loadBannerAd();
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: kBannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) { _bannerFailures = 0; if (mounted) setState(() => _bannerLoaded = true); },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _bannerAd = null; // bozuk reklam ekranda gösterilmesin
          debugPrint("Banner yüklenemedi: $error");
          if (!mounted) return;
          setState(() => _bannerLoaded = false);
          _bannerRetry?.cancel();
          _bannerRetry = Timer(adRetryDelay(++_bannerFailures), _onAdsAllowed);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    AdConsent.canShowAds.removeListener(_onAdsAllowed);
    _bannerRetry?.cancel();
    _bannerAd?.dispose();
    _nameCtrl.dispose();
    _saveDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    gameConnection.stopAll();
    _globalMsgStream.close();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          playerName = p.getString('player_name') ?? "Oyuncu ${Random().nextInt(1000)}";
          _nameCtrl.text = playerName;
          int avIdx = p.getInt('avatar_index') ?? 0;
          if (avIdx < 0 || avIdx >= avatarList.length) avIdx = 0;
          selectedAvatarIndex = avIdx;
          int themeIdx = p.getInt('theme_index') ?? 0;
          if (themeIdx < 0 || themeIdx >= LobbyTheme.values.length) themeIdx = 0;
          currentTheme = LobbyTheme.values[themeIdx];
        });
      }
    } catch (e) {
      debugPrint("User data load error: $e");
    }
  }

  void _saveUserData() async {
    final p = await SharedPreferences.getInstance();
    p.setString('player_name', playerName);
    p.setInt('avatar_index', selectedAvatarIndex);
    p.setInt('theme_index', currentTheme.index);
  }

  Future<void> _safeSendPayload(String endpointId, Map<String, dynamic> data) =>
      gameConnection.send(endpointId, data);

  // Bağlantıda görünen isim: "isim|avatar|oyuncuKimliği|protokolSürümü"
  String get _localName => "$playerName|$selectedAvatarIndex|$playerId|$kProtocolVersion";

  void _broadcastToAll(Map<String, dynamic> data) {
    // Oyuncular oyuncu kimliğiyle tutulur; mesaj göndermek için bağlantı kimliği (endpointId) kullanılır.
    for (var p in connectedPlayers.values) {
      final eid = p['endpointId'];
      if (eid != null) _safeSendPayload(eid, data);
    }
  }

  // Bağlantı kimliğinden (endpointId) oyuncu kimliğini bulur.
  String? _pidForEndpoint(String endpointId) {
    for (var e in connectedPlayers.entries) {
      if (e.value['endpointId'] == endpointId) return e.key;
    }
    return null;
  }

  void _genLetter() {
    const l = "ABCÇDEFGHIİJKLMNOÖPRSŞTUÜVYZ";
    setState(() => currentSelectedLetter = l[Random().nextInt(l.length)]);
  }

  void startAdvertising() async {
    try {
      if (!await Permission.location.isGranted) {
        await Permission.location.request();
      }
      bool res = await gameConnection.startHosting(
        localName: _localName,
        onConnectionRequest: onConn,
        onConnectionResult: (id, result) {
          if (result == ConnResult.connected) {
            if (isHost) _syncPlayers();
          } else if (result == ConnResult.error) {
            _tip("Bağlantı kurulamadı.");
          }
        },
        onDisconnected: (endpointId) {
          final pid = _pidForEndpoint(endpointId) ?? endpointId;
          setState(() {
            if (connectedPlayers.containsKey(pid)) {
              disconnectedPlayers[pid] = connectedPlayers[pid]!;
              connectedPlayers.remove(pid);
            }
            if (isHost) _syncPlayers();
          });
          // Oyun devam ediyorsa: kopan oyuncuyu beklemeyi bırak ve herkese haber ver
          final Map<String, dynamic> leftMsg = {'action': 'PLAYER_LEFT', 'pid': pid, 'name': disconnectedPlayers[pid]?['name'] ?? 'Bir oyuncu'};
          _globalMsgStream.add({'id': pid, 'data': leftMsg});
          _broadcastToAll({...leftMsg, 'from': playerId});
          _showReconnectDialog(pid);
        },
      );
      if (res) setState(() { isAdvertising = true; isHost = true; });
    } catch (e) { 
      _tip("Bağlantı Hatası: Lütfen Bluetooth ve Konum izinlerini/servislerini kontrol edin.");
    }
  }

  void startDiscovery() async {
    try {
      if (!await Permission.location.isGranted) {
        await Permission.location.request();
      }
      bool res = await gameConnection.startDiscovery(
        localName: _localName,
        onFound: (id, name) => setState(() => discoveredDevices[id] = name),
        onLost: (id) => setState(() => discoveredDevices.remove(id)),
      );
      if (res) setState(() => isDiscovering = true);
    } catch (e) { 
      _tip("Bağlantı Hatası: Bluetooth ve Konum izinlerini (ve Konum Servisini) kontrol edin.");
    }
  }

  // Uzak tarafın uygulama sürümü bizimkiyle aynı mı? (isim: "isim|avatar|kimlik|sürüm")
  bool _sameVersion(String endpointName) {
    final parts = endpointName.split('|');
    return parts.length >= 4 && parts[3] == '$kProtocolVersion';
  }

  void onConn(String id, String endpointName) {
    // Oda doluysa (7 oyuncu) ya da oyuncunun uygulama sürümü farklıysa bağlantıyı reddet
    if (isHost && (connectedPlayers.length >= 7 || !_sameVersion(endpointName))) {
      gameConnection.reject(id);
      return;
    }
    if (!isHost) hostId = id;
    gameConnection.accept(id, onMessage: _handleIncomingData);
    if (isHost) {
      var parts = endpointName.split('|');
      if (parts.length < 3) return; // beklenmeyen isim biçimi
      final pid = parts[2];
      setState(() {
        connectedPlayers[pid] = {'name': parts[0], 'avatar': parts[1], 'endpointId': id};
        totalScores[pid] ??= 0;
      });
    }
  }

  void _handleIncomingData(String id, Map<String, dynamic> d) {
    if (d['v'] != kProtocolVersion) return; // farklı sürümden gelen mesajı yok say
    if (isHost) {
      // Yönetici: oyunculardan sadece cevap kabul edilir.
      // Gönderen, mesajın içinden değil bağlantının kendisinden belirlenir (başkası adına cevap gönderilemez).
      final pid = _pidForEndpoint(id);
      if (d['action'] != 'SUBMIT_ANSWERS' || pid == null) return;
      _globalMsgStream.add({'id': pid, 'data': d});
      return;
    }
    if (id != hostId) return; // Oyuncu: sadece yöneticiden gelen mesajlar dikkate alınır
    if (d['action'] == 'SYNC_PLAYERS') {
      setState(() {
        connectedPlayers = Map<String, Map<String, String>>.from(
          d['players'].map((k, v) => MapEntry(k, Map<String, String>.from(v))),
        )..remove(playerId); // listede kendimiz olmasın, diğer herkes (yönetici dahil) olsun
        selectedMinutes = d['minutes'];
        selectedRounds = d['rounds'];
        currentTheme = LobbyTheme.values[d['theme']];
        botCount = d['botCount'];
        if (d['categories'] != null) categories = List<String>.from(d['categories']);
      });
    } else if (d['action'] == 'START_GAME') {
      _toGame(d['letter'], d['round'], List<String>.from(d['categories']));
    } else {
      final String senderId = d['from'] ?? _pidForEndpoint(id) ?? id;
      _globalMsgStream.add({'id': senderId, 'data': d});
    }
  }

  void _syncPlayers() {
    if (!isHost) return;
    _broadcastToAll({
      'action': 'SYNC_PLAYERS',
      'players': {
        playerId: {'name': playerName, 'avatar': '$selectedAvatarIndex'},
        for (var e in connectedPlayers.entries)
          e.key: {for (var f in e.value.entries) if (f.key != 'endpointId') f.key: f.value},
      },
      'minutes': selectedMinutes,
      'rounds': selectedRounds,
      'theme': currentTheme.index,
      'botCount': botCount,
      'categories': categories,
    });
  }

  void startGame() {
    _genLetter();
    _broadcastToAll({
      'action': 'START_GAME',
      'letter': currentSelectedLetter,
      'round': 1,
      'categories': categories,
    });
    _toGame(currentSelectedLetter, 1, categories);
  }

  void _toGame(String letter, int round, List<String> cats) {
    final themeData = lobbyThemes[currentTheme];
    Navigator.push(context, MaterialPageRoute(builder: (c) => GameTablePage(
      gameLetter: letter, currentRound: round, totalRounds: selectedRounds, 
      durationMinutes: selectedMinutes, initialTheme: themeData ?? lobbyThemes[LobbyTheme.classic]!,
      connectedPlayers: connectedPlayers, isHost: isHost, playerId: playerId, 
      playerName: playerName, playerAvatarIndex: selectedAvatarIndex, 
      msgStream: _globalMsgStream.stream, initialTotalScores: totalScores,
      categories: cats,
      onGameEnd: (newScores) { setState(() { totalScores = newScores; }); },
      botCount: botCount,
      hostId: hostId,
    )));
  }

  void _showReconnectDialog(String id) {
    String name = disconnectedPlayers[id]?['name'] ?? "Oyuncu";
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2B1E),
        title: const Text("OYUNCU AYRILDI", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
        content: Text("$name ile bağlantı koptu. Oyun onsuz devam ediyor.", style: const TextStyle(color: Colors.white)),
        actions: [
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); setState(() => disconnectedPlayers.remove(id)); },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520)),
            child: const Text("TAMAM", style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  // Katılan oyuncu: yönetici ile bağlantı koptuğunda
  void _onHostLost() {
    stopAll();
    hostId = null;
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2B1E),
        title: const Text("BAĞLANTI KOPTU", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
        content: const Text("Yönetici ile bağlantı koptu. Ana menüye dönüp tekrar katılabilirsin.", style: TextStyle(color: Colors.white)),
        actions: [
          ElevatedButton(
            onPressed: () { Navigator.of(ctx).popUntil((r) => r.isFirst); },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520)),
            child: const Text("ANA MENÜ", style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  void stopAll() {
    hostId = null; // kendimiz ayrıldığımızda "bağlantı koptu" uyarısı çıkmasın
    gameConnection.stopAll();
    setState(() { isAdvertising = false; isDiscovering = false; isHost = false; connectedPlayers.clear(); discoveredDevices.clear(); botCount = 0; });
  }

  void _tip(String m) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating)); }

  // blur: false -> arkadaki bulanıklık efekti kapalı (çok sayıda kart olan ekranlarda performans için)
  Widget _buildWoodCard({required Widget child, Color? color, double borderRadius = 20, bool blur = true}) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? const Color(0xFF5C6B3C).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: const Color(0xFFDAA520).withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), offset: const Offset(0, 6), blurRadius: 10),
          BoxShadow(color: Colors.white.withValues(alpha: 0.05), offset: const Offset(-2, -2), blurRadius: 2),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 1.5),
        child: _maybeBlur(blur, Stack(children: [
          Positioned.fill(child: Opacity(opacity: 0.03, child: const Icon(Icons.grass, size: 100, color: Colors.white))),
          Padding(padding: const EdgeInsets.all(12), child: child),
        ])),
      ),
    );
  }

  Widget _actionBtnWood({required VoidCallback onPressed, required String label, required String sub, required IconData icon, required Color color}) => GestureDetector(
    onTap: onPressed,
    child: _buildWoodCard(
      color: color,
      child: Row(children: [
        Icon(icon, color: Colors.white, size: 30),
        const SizedBox(width: 20),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 1)),
          Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
        const Spacer(),
        const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 15),
      ]),
    ),
  );

  Widget _buildAtmosphere() {
    return Stack(children: [
      Positioned.fill(child: Container(decoration: lobbyThemes[currentTheme]!.decoration)),
      Positioned(left: -100, top: -50, child: Opacity(opacity: 0.15, child: const Icon(Icons.forest, size: 400, color: Colors.black))),
      Positioned(bottom: -100, right: -80, child: Opacity(opacity: 0.1, child: const Icon(Icons.park, size: 350, color: Colors.black))),
      ...List.generate(12, (i) => const _Firefly()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        _buildAtmosphere(),
        SafeArea(
          child: Column(children: [
            _topBar(),
            Expanded(child: SingleChildScrollView(child: Column(children: [
              _profileCard(),
              if (!isAdvertising && !isDiscovering) _mainActions() else _lobbyView(),
            ]))),
            if (_bannerAd != null && _bannerLoaded) 
              Container(
                alignment: Alignment.center,
                width: _bannerAd!.size.width.toDouble(),
                height: _bannerAd!.size.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _topBar() => Padding(padding: const EdgeInsets.all(20), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text("HOŞ GELDİN", style: TextStyle(color: const Color(0xFFE6F0E0).withValues(alpha: 0.6), fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 10)),
      Text(playerName.toUpperCase(), style: const TextStyle(color: Color(0xFFE6F0E0), fontWeight: FontWeight.w900, fontSize: 24, shadows: [Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 2))])),
    ]),
    _scoreBadge(),
  ]));

  Map<String, dynamic> _getRankData() {
    if (globalTotalScore >= 9001) return {'label': 'KRAL', 'icon': Icons.workspace_premium, 'color': Colors.amberAccent};
    if (globalTotalScore >= 6001) return {'label': 'ÜSTAD', 'icon': Icons.auto_awesome, 'color': Colors.orangeAccent};
    if (globalTotalScore >= 3001) return {'label': 'USTA', 'icon': Icons.military_tech, 'color': Colors.yellowAccent};
    if (globalTotalScore >= 1001) return {'label': 'AVCI', 'icon': Icons.terrain, 'color': Colors.lightGreenAccent};
    return {'label': 'ÇAYLAK', 'icon': Icons.emoji_events, 'color': const Color(0xFFD7CCC8)};
  }

  Widget _scoreBadge() {
    final rank = _getRankData();
    return _buildWoodCard(
      color: const Color(0xFF1A2B1E).withValues(alpha: 0.8),
      borderRadius: 15,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(rank['icon'], color: rank['color'], size: 14),
            const SizedBox(width: 4),
            Text(rank['label'], style: TextStyle(color: rank['color'], fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1)),
          ]),
          const Text("PUAN", style: TextStyle(color: Colors.white38, fontSize: 7, fontWeight: FontWeight.bold)),
          Text("$globalTotalScore", style: const TextStyle(color: Color(0xFFE6F0E0), fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _profileCard() => _buildWoodCard(
    child: Column(children: [
      Stack(alignment: Alignment.bottomRight, children: [
        CircleAvatar(
          radius: 40, 
          backgroundColor: avatarList[selectedAvatarIndex]['color'], 
          child: Icon(avatarList[selectedAvatarIndex]['icon'], size: 40, color: Colors.white)
        ),
        GestureDetector(
          onTap: _showAvatarPicker, 
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFFDAA520), shape: BoxShape.circle, border: Border.all(color: Colors.white24, width: 2)),
            padding: const EdgeInsets.all(6),
            child: const Icon(Icons.edit, size: 14, color: Colors.white)
          )
        ),
      ]),
      const SizedBox(height: 10),
      TextField(
        textAlign: TextAlign.center, 
        style: const TextStyle(color: Color(0xFFE6F0E0), fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1),
        decoration: InputDecoration(
          border: InputBorder.none, 
          hintText: "İSİM YAZ...", 
          hintStyle: TextStyle(color: const Color(0xFFE6F0E0).withValues(alpha: 0.3))
        ),
        onChanged: (v) {
          setState(() => playerName = v);
          _saveDebounce?.cancel();
          _saveDebounce = Timer(const Duration(milliseconds: 500), _saveUserData);
        },
        controller: _nameCtrl,
      ),
      Image.asset(
        'assets/images/app icon.jpg',
        height: 60,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => const Text(
          "İSİM ŞEHİR", 
          style: TextStyle(
            fontSize: 36, 
            fontWeight: FontWeight.w900, 
            color: Color(0xFFE6F0E0), 
            letterSpacing: 4,
          )
        ),
      ),
    ]),
  );

  void _showAvatarPicker() {
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, builder: (c) => Container(
      decoration: const BoxDecoration(color: Color(0xFF1A2B1E), borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      padding: const EdgeInsets.all(25),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text("AVATAR SEÇ", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFE6F0E0))),
        const SizedBox(height: 20),
        GridView.builder(shrinkWrap: true, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 15, crossAxisSpacing: 15), itemCount: avatarList.length, itemBuilder: (c, i) => GestureDetector(
          onTap: () { setState(() => selectedAvatarIndex = i); _saveUserData(); Navigator.pop(context); },
          child: CircleAvatar(backgroundColor: avatarList[i]['color'].withValues(alpha: selectedAvatarIndex == i ? 1 : 0.3), child: Icon(avatarList[i]['icon'], color: selectedAvatarIndex == i ? Colors.white : avatarList[i]['color'], size: 40)),
        )),
      ]),
    ));
  }

  Widget _mainActions() => Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20), child: Column(children: [
    _actionBtnWood(onPressed: startAdvertising, label: "ODA KUR", sub: "Arkadaşlarını davet et", icon: Icons.add_circle_outline, color: const Color(0xFF5C6B3C)),
    const SizedBox(height: 15),
    _actionBtnWood(onPressed: startDiscovery, label: "ODAYA KATIL", sub: "Kurulu bir oyuna gir", icon: Icons.search, color: const Color(0xFFDAA520)),
    const SizedBox(height: 30),
    // AB kullanıcıları reklam iznini buradan değiştirebilir (Google tarafından zorunlu)
    ValueListenableBuilder<bool>(
      valueListenable: AdConsent.privacyOptionsRequired,
      builder: (context, required, _) => required
          ? TextButton.icon(
              onPressed: AdConsent.showPrivacyOptions,
              icon: const Icon(Icons.privacy_tip_outlined, color: Colors.white54, size: 16),
              label: const Text("Gizlilik ayarları", style: TextStyle(color: Colors.white54, fontSize: 12)),
            )
          : const SizedBox.shrink(),
    ),
  ]));

  Widget _lobbyView() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(children: [
      _buildWoodCard(
        color: Colors.black.withValues(alpha: 0.4),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(isHost ? "ODA AYARLARI" : "LOBİDEKİLER", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: const Color(0xFFE6F0E0), letterSpacing: 1)),
            if (isHost) const Icon(Icons.settings, color: Color(0xFFDAA520), size: 20),
          ]),
          const Divider(color: Colors.white10, height: 30),
          if (isHost) ...[
            _settingRowWood("TUR SAYISI", selectedRounds, (v) { setState(() => selectedRounds = v); _syncPlayers(); }, 1, 10),
            _settingRowWood("SÜRE (DK)", selectedMinutes, (v) { setState(() => selectedMinutes = v); _syncPlayers(); }, 1, 5),
            const SizedBox(height: 10),
            _categoryPanelWood(),
            const Divider(color: Colors.white10, height: 30),
          ],
        ]),
      ),
      const SizedBox(height: 15),
      _pList(),
      if (isHost) Padding(
        padding: const EdgeInsets.only(top: 15),
        child: Wrap(spacing: 10, children: [
          if (connectedPlayers.length < 7) _smallBtn("OYUNCU EKLE", Icons.smart_toy, () { setState(() { botCount++; String bid = "BOT_$botCount"; connectedPlayers[bid] = {'name': botNames[botCount % botNames.length], 'avatar': (botCount % 5).toString(), 'isBot': 'true'}; totalScores[bid] = 0; }); HapticFeedback.selectionClick(); _syncPlayers(); }),
          if (botCount > 0) _smallBtn("OYUNCU SİL", Icons.remove_circle, () { setState(() { String bid = "BOT_$botCount"; connectedPlayers.remove(bid); totalScores.remove(bid); botCount--; }); HapticFeedback.lightImpact(); _syncPlayers(); }, isRed: true),
        ]),
      ),
      if (isHost && (connectedPlayers.isNotEmpty || botCount > 0)) Padding(padding: const EdgeInsets.only(top: 20), child: _actionBtnWood(onPressed: () { HapticFeedback.heavyImpact(); startGame(); }, label: "OYUNU BAŞLAT", sub: "Herkes hazırsa başla!", icon: Icons.play_arrow, color: const Color(0xFF1B5E20))),
      if (isDiscovering) ...discoveredDevices.entries.map((e) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: _buildWoodCard(color: const Color(0xFF1A2B1E), blur: false, child: ListTile(leading: const Icon(Icons.wifi_tethering, color: Color(0xFFDAA520)), title: Text(e.value.split('|').first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), trailing: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520), foregroundColor: Colors.black), onPressed: () {
          HapticFeedback.lightImpact();
          if (!_sameVersion(e.value)) { _tip("Bu odanın uygulama sürümü farklı. Lütfen iki telefonda da uygulamayı güncelleyin."); return; }
          gameConnection.requestConnection(
            localName: _localName,
            endpointId: e.key,
            onConnectionRequest: onConn,
            onConnectionResult: (id, result) { if (result != ConnResult.connected) _tip("Odaya katılınamadı (oda dolu olabilir)."); },
            onDisconnected: (id) { if (id == hostId) _onHostLost(); },
          );
        }, child: const Text("Katıl")))),
      )),
      const SizedBox(height: 20),
      TextButton.icon(onPressed: stopAll, icon: const Icon(Icons.exit_to_app, color: Colors.redAccent), label: const Text("AYRIL", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, letterSpacing: 1))),
    ]),
  );

  Widget _smallBtn(String l, IconData i, VoidCallback onTap, {bool isRed = false}) => GestureDetector(
    onTap: onTap,
    child: _buildWoodCard(color: isRed ? Colors.red.shade900 : Colors.blue.shade900, borderRadius: 12, blur: false, child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 14, color: Colors.white), const SizedBox(width: 5), Text(l, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))])),
  );

  Widget _settingRowWood(String t, int v, Function(int) onC, int min, int max) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white70)),
    Row(children: [
      IconButton(onPressed: v > min ? () => onC(v - 1) : null, icon: const Icon(Icons.remove_circle_outline, color: Colors.white)),
      Text("$v", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
      IconButton(onPressed: v < max ? () => onC(v + 1) : null, icon: const Icon(Icons.add_circle_outline, color: Colors.white)),
    ]),
  ]));

  Widget _categoryPanelWood() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text("KATEGORİLER", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFFE6F0E0))),
        Text("${categories.length}/12", style: TextStyle(fontSize: 11, color: const Color(0xFFE6F0E0).withValues(alpha: 0.5))),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ...categories.map((c) => Chip(
          label: Text(c, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
          backgroundColor: const Color(0xFF5C6B3C),
          onDeleted: categories.length > 3 ? () { setState(() => categories.remove(c)); _syncPlayers(); } : null,
          deleteIcon: const Icon(Icons.cancel, size: 14, color: Colors.white70),
          side: BorderSide(color: const Color(0xFFDAA520).withValues(alpha: 0.2)),
        )),
        if (categories.length < 12) ActionChip(
          label: const Text("+ EKLE", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.black)),
          onPressed: _showAddCatDialog,
          backgroundColor: const Color(0xFFDAA520),
          padding: EdgeInsets.zero,
        ),
      ]),
    ]);
  }

  void _showAddCatDialog() {
    TextEditingController c = TextEditingController();
    String? errorText;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) => AlertDialog(
      backgroundColor: const Color(0xFF1A2B1E),
      title: const Text("Yeni Kategori", style: TextStyle(color: Color(0xFFE6F0E0))),
      content: TextField(
        controller: c,
        decoration: InputDecoration(hintText: "Örn: Dizi Karakteri", hintStyle: const TextStyle(color: Colors.white24), errorText: errorText),
        maxLength: 15,
        style: const TextStyle(color: Colors.white),
        onChanged: (_) { if (errorText != null) setDialogState(() => errorText = null); },
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("İPTAL", style: TextStyle(color: Colors.white54))),
        ElevatedButton(onPressed: () {
          final yeni = c.text.trim();
          if (yeni.isEmpty) return;
          // Aynı kategori (büyük/küçük harf ve İ/ı farkı gözetmeden) zaten varsa ekleme
          if (categories.any((k) => trNormalize(k) == trNormalize(yeni))) {
            setDialogState(() => errorText = "Bu kategori zaten var");
            return;
          }
          setState(() => categories.add(yeni));
          _syncPlayers();
          Navigator.pop(ctx);
        }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520), foregroundColor: Colors.black), child: const Text("EKLE")),
      ],
    )));
  }

  Widget _pList() => _buildWoodCard(
    color: Colors.black.withValues(alpha: 0.3),
    borderRadius: 25,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text("ORMAN SAKİNLERİ", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFDAA520), fontSize: 11, letterSpacing: 2)),
      const Divider(color: Colors.white10),
      Flexible(child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
        _pItem(playerName, selectedAvatarIndex, true),
        ...connectedPlayers.values.map((p) => _pItem(p['name']!, int.parse(p['avatar']!), false, isBot: p['isBot'] == 'true')),
      ])),
    ]),
  );

  Widget _pItem(String n, int a, bool isMe, {bool isBot = false}) => ListTile(
    dense: true,
    leading: CircleAvatar(radius: 15, backgroundColor: avatarList[a]['color'], child: Icon(avatarList[a]['icon'], color: Colors.white, size: 16)),
    title: Text(n, style: TextStyle(fontWeight: isMe ? FontWeight.w900 : FontWeight.bold, color: const Color(0xFFE6F0E0), fontSize: 14)),
    trailing: isMe 
      ? Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFDAA520), borderRadius: BorderRadius.circular(4)), child: const Text("SEN", style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.bold))) 
      : (isBot ? const Icon(Icons.smart_toy, size: 14, color: Colors.white54) : const Icon(Icons.check_circle, color: Color(0xFF00FA9A), size: 14)),
  );
}

enum GameState { selectingLetter, writing, collecting, tableWaiting, scoring, roundSummary, results }

class GameTablePage extends StatefulWidget {
  final String gameLetter;
  final int currentRound, totalRounds, durationMinutes;
  final LobbyThemeData initialTheme;
  final Map<String, Map<String, String>> connectedPlayers;
  final bool isHost;
  final String playerId, playerName;
  final String? hostId;
  final int botCount;
  final Stream<Map<String, dynamic>> msgStream;
  final Map<String, int> initialTotalScores;
  final Function(Map<String, int>) onGameEnd;
  final int playerAvatarIndex;
  final List<String> categories;

  const GameTablePage({
    super.key, 
    required this.gameLetter, 
    required this.currentRound, 
    required this.totalRounds, 
    required this.durationMinutes, 
    required this.initialTheme, 
    required this.connectedPlayers, 
    required this.isHost, 
    required this.playerId, 
    required this.playerName, 
    required this.playerAvatarIndex, 
    required this.msgStream, 
    required this.initialTotalScores, 
    required this.onGameEnd, 
    required this.categories,
    required this.botCount,
    this.hostId,
  });

  @override
  State<GameTablePage> createState() => _GameTablePageState();
}

class _GameTablePageState extends State<GameTablePage> with TickerProviderStateMixin {
  GameState state = GameState.selectingLetter;
  late int timeLeft;
  Timer? gameTimer;
  StreamSubscription? _msgSub;
  late ConfettiController _confettiCtrl;
  late ConfettiController _fireworkCtrl;
  late AnimationController _timerAnimCtrl;
  final FlutterTts _tts = FlutterTts();
  late AnimationController _wheelAnimCtrl;
  double _wheelRotation = 0;
  bool _isSpinning = false;
  dynamic _lastResult;
  String? currentSpinnerId;
  List<String> activePlayerIds = [];
  String currentRoundLetter = "";

  final List<String> wheelItems = [
    "A", "B", "C", "Ç", "D", "E", "F", "G", "H", "I", "İ", "J", "K", "L", "M", "N", "O", "Ö", "P", "R", "S", "Ş", "T", "U", "Ü", "V", "Y", "Z"
  ];

  Map<String, TextEditingController> ctrls = {};
  late List<String> categories;
  Map<String, Map<String, String>> allPlayerAnswers = {};
  Map<String, IconData> catIcons = {
    "İsim": Icons.person, "Şehir": Icons.location_city, "Ülke": Icons.public,
    "Hayvan": Icons.pets, "Bitki": Icons.local_florist, "Yemek": Icons.fastfood,
    "Eşya": Icons.chair, "Renk": Icons.palette, "Ünlü": Icons.star, "İş/Meslek": Icons.work
  };
  Map<String, Map<String, int>> playerCategoryScores = {};
  Map<String, int> cumulativeScores = {};
  Map<String, int> roundTotals = {};
  int currentCategoryIndex = 0;
  bool hasFinished = false;
  String? firstToFinish;
  Set<String> manuallyRevokedBonuses = {};

  @override
  void initState() {
    super.initState();
    categories = widget.categories;
    currentRoundLetter = widget.gameLetter;
    activePlayerIds = [widget.playerId, ...widget.connectedPlayers.keys]..sort();
    currentSpinnerId = activePlayerIds[(widget.currentRound - 1) % activePlayerIds.length];
    cumulativeScores = Map<String, int>.from(widget.initialTotalScores);
    for (var c in categories) { ctrls[c] = TextEditingController(); }
    allPlayerAnswers.clear();
    _confettiCtrl = ConfettiController(duration: const Duration(seconds: 2));
    _fireworkCtrl = ConfettiController(duration: const Duration(seconds: 3));
    _timerAnimCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500), lowerBound: 0.9, upperBound: 1.2);
    _wheelAnimCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 7));
    timeLeft = widget.durationMinutes * 60;
    _tts.setLanguage("tr-TR");
    _msgSub = widget.msgStream.listen(_hGameMsg);
    if (currentSpinnerId!.startsWith("BOT_") && widget.isHost) {
      Timer(const Duration(seconds: 2), _spinWheel);
    }
    if (AdConsent.canShowAds.value) _gameInterstitial.ensureLoaded(); // Reklamı önceden belleğe al (izin varsa)
  }

  void _showInterstitialAd(VoidCallback onComplete) {
    final ad = _gameInterstitial.take();
    if (ad != null) {
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          onComplete();
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          ad.dispose();
          onComplete();
        },
      );
      ad.show();
    } else {
      onComplete();
    }
  }

  @override
  void dispose() {
    gameTimer?.cancel(); _msgSub?.cancel(); _confettiCtrl.dispose(); _fireworkCtrl.dispose(); _timerAnimCtrl.dispose(); _wheelAnimCtrl.dispose(); super.dispose();
  }

  // blur: false -> arkadaki bulanıklık efekti kapalı (çok sayıda kart olan ekranlarda performans için)
  Widget _buildWoodCard({required Widget child, Color? color, double borderRadius = 20, bool blur = true}) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? const Color(0xFF5C6B3C).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: const Color(0xFFDAA520).withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), offset: const Offset(0, 6), blurRadius: 10),
          BoxShadow(color: Colors.white.withValues(alpha: 0.05), offset: const Offset(-2, -2), blurRadius: 2),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 1.5),
        child: _maybeBlur(blur, Stack(children: [
          Positioned.fill(child: Opacity(opacity: 0.03, child: const Icon(Icons.park, size: 100, color: Colors.white))),
          Padding(padding: const EdgeInsets.all(12), child: child),
        ])),
      ),
    );
  }

  Widget _actionBtnWood({required VoidCallback onPressed, required String label, required String sub, required IconData icon, required Color color}) => GestureDetector(
    onTap: onPressed,
    child: _buildWoodCard(
      color: color,
      child: Row(children: [
        Icon(icon, color: Colors.white, size: 30),
        const SizedBox(width: 20),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 1)),
          Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
        const Spacer(),
        const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 15),
      ]),
    ),
  );

  Widget _buildAtmosphere() {
    return Stack(children: [
      Positioned.fill(child: Container(decoration: widget.initialTheme.decoration)),
      Positioned(left: -100, top: -50, child: Opacity(opacity: 0.15, child: const Icon(Icons.forest, size: 400, color: Colors.black))),
      Positioned(bottom: -100, right: -80, child: Opacity(opacity: 0.1, child: const Icon(Icons.park, size: 350, color: Colors.black))),
      ...List.generate(12, (i) => const _Firefly()),
    ]);
  }

  void _send(Map<String, dynamic> d) {
    final msg = {...d, 'from': widget.playerId}; // gönderenin oyuncu kimliği
    if (widget.isHost) {
      for (var p in widget.connectedPlayers.values) {
        final eid = p['endpointId'];
        if (eid != null) _safeSendPayload(eid, msg);
      }
    } else if (widget.hostId != null) {
      _safeSendPayload(widget.hostId!, msg);
    }
  }

  Future<void> _safeSendPayload(String endpointId, Map<String, dynamic> data) =>
      gameConnection.send(endpointId, data);

  void _spinWheel() {
    if (_isSpinning) return;
    int targetIdx = Random().nextInt(wheelItems.length);
    double segmentAngle = 360 / wheelItems.length;
    double currentRotation = _wheelRotation;
    double targetBase = 270 - (targetIdx * segmentAngle + segmentAngle / 2);
    double targetRotation = currentRotation + 1800 + ((targetBase - (currentRotation % 360) + 360) % 360);
    _send({'action': 'WHEEL_SPIN', 'targetIdx': targetIdx, 'rotation': targetRotation});
    _animateWheel(targetIdx, targetRotation);
  }

  void _animateWheel(int idx, double rotation) {
    setState(() { _isSpinning = true; _lastResult = null; });
    _wheelAnimCtrl.reset();
    final anim = Tween<double>(begin: _wheelRotation, end: rotation).animate(CurvedAnimation(parent: _wheelAnimCtrl, curve: Curves.easeOutCirc));
    void onTick() { if (mounted) setState(() => _wheelRotation = anim.value); }
    _wheelAnimCtrl.addListener(onTick);
    _wheelAnimCtrl.forward().then((_) {
      _wheelAnimCtrl.removeListener(onTick);
      if (!mounted) return;
      setState(() {
        _isSpinning = false;
        _lastResult = wheelItems[idx];
        if (_lastResult is String) {
          currentRoundLetter = _lastResult;
          _tts.speak("Harfimiz $currentRoundLetter");
          _tip("HARF SEÇİLDİ: $currentRoundLetter");
        }
      });
    });
  }

  void _selectLetterManually() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2B1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: const Color(0xFFDAA520), width: 2)),
        title: const Text("HARF SEÇ", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 2)),
        content: SizedBox(
          width: double.maxFinite,
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10),
            itemCount: wheelItems.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () {
                  String selected = wheelItems[index];
                  setState(() { _lastResult = selected; currentRoundLetter = selected; });
                  _send({'action': 'MANUAL_LETTER_SELECT', 'letter': selected});
                  Navigator.pop(ctx);
                },
                child: Container(
                  decoration: BoxDecoration(color: const Color(0xFFDAA520), borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))]),
                  alignment: Alignment.center,
                  child: Text(wheelItems[index], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF1A2B1E))),
                ),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("İPTAL", style: TextStyle(color: Color(0xFFDAA520))))],
      ),
    );
  }

  void _startWritingPhase() {
    if (currentRoundLetter.isEmpty) return;
    if (widget.isHost) _processBots();
    _send({'action': 'START_WRITING', 'letter': currentRoundLetter});
    setState(() { state = GameState.writing; });
    _startTimer();
  }

  void _startTimer() {
    gameTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (timeLeft > 0) { 
          timeLeft--; 
          if (timeLeft <= 10) {
            _timerAnimCtrl.repeat(reverse: true);
            HapticFeedback.selectionClick(); // Tik-tok sesi hissi
            if (timeLeft == 5) _tts.speak("Son beş saniye");
          }
        } else { 
          t.cancel(); 
          _timerAnimCtrl.stop(); 
          _tts.speak("Süre doldu");
          _finishWriting(manual: false); 
        }
      }); 
    }); 
  }

  void _finishWriting({bool manual = false}) {
    if (hasFinished) return;
    bool isFirst = false;
    if (manual && firstToFinish == null) {
      isFirst = true;
      firstToFinish = widget.playerId;
      if (timeLeft > 10) {
        setState(() => timeLeft = 10);
        if (widget.isHost) _send({'action': 'SHORTEN_TIMER', 'timeLeft': 10});
      }
    }
    setState(() { hasFinished = true; state = GameState.collecting; });
    Map<String, String> myAns = {};
    for (var c in categories) { myAns[c] = ctrls[c]!.text.trim(); }
    allPlayerAnswers[widget.playerId] = myAns;
    _send({'action': 'SUBMIT_ANSWERS', 'answers': myAns, 'isFirst': isFirst});
    _checkAllAnswers();
  }

  // Oyun mesajlarını hata yakalayıcıyla işler: bozuk bir mesaj uygulamayı bozmaz, yok sayılır.
  void _hGameMsg(Map<String, dynamic> msg) {
    try {
      _handleGameMsg(msg);
    } catch (e) {
      debugPrint("Oyun mesajı işlenemedi: $e");
    }
  }

  void _handleGameMsg(Map<String, dynamic> msg) {
    String id = msg['id']; Map<String, dynamic> d = msg['data'];
    if (d['action'] == 'WHEEL_SPIN') {
      _animateWheel(d['targetIdx'], d['rotation']);
    } else if (d['action'] == 'MANUAL_LETTER_SELECT') {
      setState(() { _lastResult = d['letter']; currentRoundLetter = d['letter']; });
      _tip("YÖNETİCİ HARFİ SEÇTİ: ${d['letter']}");
    } else if (d['action'] == 'START_WRITING') {
      setState(() { currentRoundLetter = d['letter']; state = GameState.writing; });
      _startTimer();
    } else if (d['action'] == 'SYNC_CUMULATIVE') {
      setState(() { cumulativeScores = Map<String, int>.from(d['scores']); });
    } else if (d['action'] == 'SUBMIT_ANSWERS') {
      if (d['isFirst'] == true) {
        setState(() { firstToFinish ??= id; if (timeLeft > 10) timeLeft = 10; });
        if (widget.isHost) _send({'action': 'SHORTEN_TIMER', 'timeLeft': 10});
      }
      setState(() { allPlayerAnswers[id] = Map<String, String>.from(d['answers']); });
      _checkAllAnswers();
    } else if (d['action'] == 'SHORTEN_TIMER') {
      setState(() => timeLeft = d['timeLeft']);
    } else if (d['action'] == 'SYNC_SCORES') {
      _stopTimer();
      setState(() { 
        playerCategoryScores = Map<String, Map<String, int>>.from(d['catScores'].map((k, v) => MapEntry(k, Map<String, int>.from(v))));
        allPlayerAnswers = Map<String, Map<String, String>>.from(d['allAnswers'].map((k, v) => MapEntry(k, Map<String, String>.from(v))));
        firstToFinish = d['firstToFinish'];
        state = GameState.scoring; currentCategoryIndex = 0;
      });
    } else if (d['action'] == 'UPDATE_MANUAL_SCORE') {
      setState(() { playerCategoryScores[d['pid']]![d['cat']] = d['score']; if (d['forceIdx'] != null) currentCategoryIndex = d['forceIdx']; });
    } else if (d['action'] == 'SYNC_SCORING_INDEX') {
      setState(() { currentCategoryIndex = d['index']; });
    } else if (d['action'] == 'TOGGLE_BONUS_REVOKE') {
      setState(() {
        if (d['revoked']) {
          manuallyRevokedBonuses.add(d['pid']);
        } else {
          manuallyRevokedBonuses.remove(d['pid']);
        }
      });
    } else if (d['action'] == 'MOVE_TO_ROUND_SUMMARY') {
      setState(() { state = GameState.roundSummary; roundTotals = Map<String, int>.from(d['totals']); cumulativeScores = Map<String, int>.from(d['cumulative']); });
      _confettiCtrl.play();
    } else if (d['action'] == 'NEXT_ROUND') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => GameTablePage(
        gameLetter: d['letter'], currentRound: d['round'], totalRounds: widget.totalRounds,
        durationMinutes: widget.durationMinutes, initialTheme: widget.initialTheme,
        connectedPlayers: widget.connectedPlayers, isHost: widget.isHost,
        playerId: widget.playerId, playerName: widget.playerName, 
        playerAvatarIndex: widget.playerAvatarIndex, msgStream: widget.msgStream,
        initialTotalScores: cumulativeScores, onGameEnd: widget.onGameEnd,
        categories: categories, botCount: widget.botCount, hostId: widget.hostId,
      )));
    } else if (d['action'] == 'PLAYER_LEFT') {
      final left = d['pid'];
      if (left is String && left != widget.playerId && activePlayerIds.contains(left)) {
        widget.connectedPlayers.remove(left);
        setState(() { activePlayerIds.remove(left); allPlayerAnswers.remove(left); });
        _tip("${d['name'] ?? 'Bir oyuncu'} oyundan ayrıldı");
        // Hâlâ cevap bekleniyorsa, kalanlar tamamsa puanlamaya geç
        if (widget.isHost && (state == GameState.writing || state == GameState.collecting)) _checkAllAnswers();
      }
    } else if (d['action'] == 'GAME_OVER') {
      _showInterstitialAd(() {
        setState(() { state = GameState.results; });
        _fireworkCtrl.play();
        _updateGlobalScore();
      });
    }
  }

  // Yazma süresi bitti ya da herkes cevap verdi: sayacı, kırmızı yanıp sönmeyi ve sesli uyarıları durdur
  void _stopTimer() {
    gameTimer?.cancel();
    _timerAnimCtrl.stop();
  }

  void _checkAllAnswers() {
    if (!widget.isHost) return;
    if (allPlayerAnswers.length >= activePlayerIds.length) {
      _stopTimer();
      _autoCalculateCategoryScores();
      _send({'action': 'SYNC_SCORES', 'catScores': playerCategoryScores, 'allAnswers': allPlayerAnswers, 'firstToFinish': firstToFinish});
      setState(() { state = GameState.scoring; currentCategoryIndex = 0; });
    }
  }

  void _processBots() {
    for (var bid in widget.connectedPlayers.keys) {
      if (bid.startsWith("BOT_")) {
        Map<String, String> bAns = {};
        for (var c in categories) { 
          // %70 ihtimalle cevap verir; uygun kelime bilmiyorsa boş bırakır
          bAns[c] = Random().nextDouble() < 0.7 ? pickBotAnswer(c, currentRoundLetter, Random()) : "";
        }
        allPlayerAnswers[bid] = bAns;
      }
    }
  }

  void _autoCalculateCategoryScores() {
    playerCategoryScores = calculateCategoryScores(
      playerIds: activePlayerIds,
      categories: categories,
      answers: allPlayerAnswers,
      letter: currentRoundLetter,
    );
  }

  void _syncManualScore(String pid, String cat, int score) {
    if (!widget.isHost) return;
    setState(() { playerCategoryScores[pid]![cat] = score; });
    _send({'action': 'UPDATE_MANUAL_SCORE', 'pid': pid, 'cat': cat, 'score': score, 'forceIdx': currentCategoryIndex});
  }

  void _toggleBonusRevoke(String pid) {
    if (!widget.isHost) return;
    bool isCurrentlyRevoked = manuallyRevokedBonuses.contains(pid);
    setState(() { if (isCurrentlyRevoked) { manuallyRevokedBonuses.remove(pid); } else { manuallyRevokedBonuses.add(pid); } });
    _send({'action': 'TOGGLE_BONUS_REVOKE', 'pid': pid, 'revoked': !isCurrentlyRevoked});
  }

  void _updateGlobalScore() async {
    final prefs = await SharedPreferences.getInstance();
    int current = prefs.getInt('global_total_score') ?? 0;
    int myScore = cumulativeScores[widget.playerId] ?? 0;
    await prefs.setInt('global_total_score', current + myScore);
    widget.onGameEnd(cumulativeScores);
  }

  void _tip(String m) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating)); }

  @override
  Widget build(BuildContext context) {
    if (state == GameState.selectingLetter) return _wheelView();
    if (state == GameState.results) return _resultsView();
    Orientation o = MediaQuery.of(context).orientation;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          decoration: widget.initialTheme.decoration,
          child: Stack(children: [
            if (timeLeft <= 10 && state == GameState.writing)
              Positioned.fill(
                child: ScaleTransition(
                  scale: _timerAnimCtrl,
                  child: Container(decoration: BoxDecoration(color: timeLeft % 2 == 0 ? Colors.red.withValues(alpha: 0.1) : Colors.transparent)),
                ),
              ),
            _buildBody(o),
            Align(alignment: Alignment.topCenter, child: IgnorePointer(child: ConfettiWidget(confettiController: _confettiCtrl, blastDirectionality: BlastDirectionality.explosive))),
          ]),
        ),
      ),
    );
  }

  Widget _buildBody(Orientation o) {
    if (state == GameState.writing) return _writingView(o);
    if (state == GameState.scoring) return _scoringView();
    if (state == GameState.roundSummary) return _roundSummaryView();
    return const Center(child: CircularProgressIndicator(color: Color(0xFFDAA520)));
  }

  Widget _gameTopBar() => Container(
    padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30))),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      _infoBox("HARF", currentRoundLetter, const Color(0xFF5C6B3C)),
      _timerBox(),
      _infoBox("TUR", "${widget.currentRound}/${widget.totalRounds}", const Color(0xFFDAA520)),
    ]),
  );

  Widget _infoBox(String t, String v, Color c) => Column(children: [
    Text(t, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
    Container(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10)), child: Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))),
  ]);

  Widget _timerBox() => Column(children: [
    Text(timeLeft <= 10 ? "ACELE ET!" : "KALAN SÜRE", style: TextStyle(color: timeLeft <= 10 ? Colors.redAccent : Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
    Text("${timeLeft ~/ 60}:${(timeLeft % 60).toString().padLeft(2, '0')}", style: TextStyle(color: timeLeft <= 10 ? Colors.redAccent : Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
  ]);

  Widget _writingView(Orientation o) {
    return Stack(children: [
      ..._buildScatteredBackground(),
      Column(children: [
        _gameTopBar(),
        Expanded(child: GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: o == Orientation.portrait ? 1 : 2, 
            childAspectRatio: o == Orientation.portrait ? 4.2 : 5, 
            mainAxisSpacing: 18, 
            crossAxisSpacing: 15
          ),
          itemCount: categories.length,
          itemBuilder: (c, i) => _catCard(categories[i]),
        )),
        if (!hasFinished) Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 25), 
          child: _actionBtnWood(
            onPressed: () => _finishWriting(manual: true),
            label: "BİTİRDİM!",
            sub: "Herkesi hızlandırmak için bas",
            icon: Icons.check_circle,
            color: const Color(0xFF1B5E20),
          ),
        ),
      ]),
    ]);
  }

  List<Widget> _buildScatteredBackground() {
    return [
      _scatteredIcon(Icons.grass, 280, bottom: -60, right: -40, opacity: 0.12, color: Colors.green, rotate: 15),
      _scatteredIcon(Icons.park, 120, top: 120, left: -20, opacity: 0.08, rotate: -10),
    ];
  }

  Widget _scatteredIcon(IconData icon, double size, {double? top, double? bottom, double? left, double? right, required double opacity, Color color = Colors.white, double rotate = 0}) {
    return Positioned(
      top: top, bottom: bottom, left: left, right: right,
      child: Transform.rotate(angle: rotate * pi / 180, child: Opacity(opacity: opacity, child: Icon(icon, size: size, color: color))),
    );
  }

  Widget _catCard(String cat) {
    bool isFilled = ctrls[cat]!.text.trim().isNotEmpty;
    IconData icon = catIcons[cat] ?? Icons.edit_note;
    return _buildWoodCard(
      color: isFilled ? const Color(0xFF5C6B3C).withValues(alpha: 0.9) : Colors.black45,
      borderRadius: 20,
      blur: false,
      child: Row(children: [
        Container(
          width: 45, height: 45,
          decoration: BoxDecoration(color: const Color(0xFFDAA520).withValues(alpha: 0.1), shape: BoxShape.circle, border: Border.all(color: const Color(0xFFDAA520).withValues(alpha: 0.3))),
          child: Center(child: Icon(icon, color: const Color(0xFFDAA520), size: 20)),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cat.toUpperCase(), style: const TextStyle(color: Color(0xFFDAA520), fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.5)),
              TextField(
                onChanged: (v) => setState(() {}),
                controller: ctrls[cat], 
                enabled: !hasFinished, 
                textCapitalization: TextCapitalization.sentences, 
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFFE6F0E0)),
                decoration: const InputDecoration(hintText: "...", hintStyle: TextStyle(color: Colors.white24, fontWeight: FontWeight.normal), border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero)
              ),
            ],
          ),
        ),
        if (isFilled) const Icon(Icons.check_circle, color: Color(0xFF00FA9A), size: 20),
      ]),
    );
  }

  Widget _scoringView() {
    String cat = categories[currentCategoryIndex];
    int playerCount = activePlayerIds.length;
    double screenW = MediaQuery.of(context).size.width;
    double screenH = MediaQuery.of(context).size.height;
    const bg = BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A2B1E), Color(0xFF0D140F)]));
    // Ortadaki kategori göstergesi (ör. "ŞEHİR 2/10")
    final catBadge = Container(
      width: 50, height: 50,
      decoration: BoxDecoration(color: const Color(0xFFDAA520).withValues(alpha: 0.2), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 8, spreadRadius: 0.5)], border: Border.all(color: const Color(0xFFDAA520).withValues(alpha: 0.5), width: 0.8)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(cat.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFDAA520), fontSize: 7, fontWeight: FontWeight.w900)),
        Text("${currentCategoryIndex + 1}/${categories.length}", style: const TextStyle(color: Colors.white38, fontSize: 6)),
      ]),
    );
    // 5 ve daha fazla oyuncu: kartlar üst üste binmesin diye iki sütunlu, kaydırılabilir düzen
    if (playerCount > 4) {
      final gridCardWidth = (screenW - 36) / 2;
      return Container(
        width: double.infinity, height: double.infinity,
        decoration: bg,
        child: SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.only(top: 12), child: catBadge),
          Expanded(child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
              for (final pid in activePlayerIds) _playerScoreCard(pid, cat, gridCardWidth),
            ]),
          )),
          Padding(padding: const EdgeInsets.only(bottom: 24, top: 8), child: _scoringActionBtn()),
        ])),
      );
    }
    // 2-4 oyuncu: masa düzeni (oval). Kart genişliği dar ekranda kenardan taşmayacak şekilde küçülür.
    double cardWidth = min(170.0, screenW * 0.44 - 10);
    return Container(
      width: double.infinity, height: double.infinity,
      decoration: bg,
      child: Stack(alignment: Alignment.center, children: [
        ...List.generate(playerCount, (i) {
          String pid = activePlayerIds[i];
          double angle = (2 * pi / playerCount) * i - (pi / 2); 
          double radiusX = screenW * 0.28; double radiusY = screenH * 0.32;
          return Positioned(left: screenW / 2 + cos(angle) * radiusX - (cardWidth / 2), top: screenH / 2 + sin(angle) * radiusY - 80, child: _playerScoreCard(pid, cat, cardWidth));
        }),
        catBadge,
        Positioned(bottom: 40, child: _scoringActionBtn()),
      ]),
    );
  }

  Widget _playerScoreCard(String pid, String cat, double width) {
    bool isMe = pid == widget.playerId;
    var pData = isMe ? null : widget.connectedPlayers[pid];
    String name = isMe ? widget.playerName : (pData?['name'] ?? "Oyuncu");
    int avatar = isMe ? widget.playerAvatarIndex : int.parse(pData?['avatar'] ?? "0");
    String answer = allPlayerAnswers[pid]?[cat] ?? "";
    int currentScore = playerCategoryScores[pid]?[cat] ?? 0;
    bool isBonusRevoked = manuallyRevokedBonuses.contains(pid);
    return AnimatedScale(
      duration: const Duration(milliseconds: 300), scale: 1.0,
      child: _buildWoodCard(
        color: isMe ? const Color(0xFF5C6B3C).withValues(alpha: 0.9) : const Color(0xFF1A2B1E).withValues(alpha: 0.9),
        borderRadius: 18,
        blur: false,
        child: SizedBox(
          width: width - 24,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              CircleAvatar(radius: 12, backgroundColor: avatarList[avatar]['color'], child: Icon(avatarList[avatar]['icon'], size: 12, color: Colors.white)),
              const SizedBox(width: 6),
              Expanded(child: Text(name.toUpperCase(), style: const TextStyle(color: Color(0xFFE6F0E0), fontSize: 9, fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis)),
              Text("+$currentScore", style: const TextStyle(color: Color(0xFF00FA9A), fontSize: 10, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 6),
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8)), child: Text(answer.isEmpty ? "-" : answer, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFFE6F0E0)), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (pid == firstToFinish) ...[
              const SizedBox(height: 4),
              GestureDetector(
                onTap: widget.isHost ? () => _toggleBonusRevoke(pid) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(color: isBonusRevoked ? Colors.red.shade900 : const Color(0xFFDAA520).withValues(alpha: 0.8), borderRadius: BorderRadius.circular(4)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(isBonusRevoked ? "☹️" : "⚡", style: const TextStyle(fontSize: 10)),
                    const SizedBox(width: 2),
                    Text(isBonusRevoked ? "BONUS İPTAL" : "+15 HIZ", style: const TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ],
            if (widget.isHost) ...[
              const SizedBox(height: 8),
              Row(children: [
                for (final v in [0, 5, 10, 20])
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: _miniScoreBtn(pid, cat, v, "$v", currentScore == v))),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _miniScoreBtn(String pid, String cat, int val, String label, bool active) {
    return InkWell(
      onTap: () => _syncManualScore(pid, cat, val),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: active ? const Color(0xFFDAA520) : Colors.black26, borderRadius: BorderRadius.circular(6), border: Border.all(color: active ? Colors.white : Colors.white10)),
        child: Center(child: Text(label, style: TextStyle(color: active ? Colors.black : Colors.white70, fontSize: 8, fontWeight: FontWeight.w900))),
      ),
    );
  }

  Widget _scoringActionBtn() {
    if (!widget.isHost) return Container(padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12), decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(20)), child: const Text("YÖNETİCİ PUANLIYOR...", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)));
    return ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15), elevation: 10, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
      onPressed: () {
        if (currentCategoryIndex < categories.length - 1) {
          int nextIdx = currentCategoryIndex + 1;
          setState(() => currentCategoryIndex = nextIdx);
          _send({'action': 'SYNC_SCORING_INDEX', 'index': nextIdx});
        } else {
          Map<String, int> totals = {};
          for (var pid in activePlayerIds) {
            int sum = 0; playerCategoryScores[pid]?.forEach((cat, score) => sum += score);
            if (pid == firstToFinish && !manuallyRevokedBonuses.contains(pid)) sum += 15;
            totals[pid] = sum; cumulativeScores[pid] = (cumulativeScores[pid] ?? 0) + sum;
          }
          _send({'action': 'MOVE_TO_ROUND_SUMMARY', 'totals': totals, 'cumulative': cumulativeScores});
          setState(() { roundTotals = totals; state = GameState.roundSummary; });
          _confettiCtrl.play();
        }
      }, 
      child: Text(currentCategoryIndex < categories.length - 1 ? "SONRAKİ KATEGORİ" : "TUR SONUCUNU GÖR", style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1))
    );
  }

  Widget _roundSummaryView() {
    int maxScore = roundTotals.values.isEmpty ? 0 : roundTotals.values.reduce(max);
    List<String> winners = roundTotals.entries.where((e) => e.value == maxScore).map((e) => e.key).toList();
    bool isDraw = winners.length > 1;
    String winnerText = isDraw ? "DOSTLUK KAZANDI (BERABERE)" : (winners.first == widget.playerId ? "SEN" : (widget.connectedPlayers[winners.first]?['name'] ?? "Oyuncu")).toUpperCase();
    return Center(child: SingleChildScrollView(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(isDraw ? Icons.handshake : Icons.emoji_events, size: 80, color: const Color(0xFFDAA520)),
        Text(isDraw ? "BERABERLİK" : "TURUN GALİBİ", style: const TextStyle(color: Color(0xFFE6F0E0), fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 2)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(winnerText, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 10)]))),
        const SizedBox(height: 30),
        _buildWoodCard(color: Colors.black45, child: Container(
            width: 280, padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(children: [
              const Text("PUAN TABLOSU", style: TextStyle(color: Color(0xFFDAA520), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
              const Divider(color: Colors.white10, height: 20),
              ...activePlayerIds.map((pid) {
                bool isWinner = winners.contains(pid);
                return Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10), child: Row(children: [
                    Icon(isWinner ? (isDraw ? Icons.people : Icons.star) : Icons.person, color: isWinner ? const Color(0xFFDAA520) : Colors.white38, size: 20),
                    const SizedBox(width: 10),
                    Text(pid == widget.playerId ? "SEN" : (widget.connectedPlayers[pid]?['name'] ?? "Bot"), style: TextStyle(color: isWinner ? Colors.white : const Color(0xFFE6F0E0), fontWeight: isWinner ? FontWeight.w900 : FontWeight.normal)),
                    const Spacer(),
                    Text("+${roundTotals[pid]}", style: const TextStyle(color: Color(0xFF00FA9A), fontWeight: FontWeight.bold)),
                    const SizedBox(width: 8),
                    Text("${cumulativeScores[pid]}", style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                  ]));
              }),
            ]),
          )),
        const SizedBox(height: 40),
        if (widget.isHost) Padding(padding: const EdgeInsets.symmetric(horizontal: 40), child: _actionBtnWood(
          onPressed: () {
            Map<String, dynamic> msg;
            if (widget.currentRound < widget.totalRounds) {
              const l = "ABCÇDEFGHIİJKLMNOÖPRSŞTUÜVYZ";
              msg = {'action': 'NEXT_ROUND', 'letter': l[Random().nextInt(l.length)], 'round': widget.currentRound + 1};
            } else {
              msg = {'action': 'GAME_OVER'};
            }
            _send(msg);
            _hGameMsg({'id': widget.playerId, 'data': msg});
          },
            label: widget.currentRound < widget.totalRounds ? "SONRAKİ TUR" : "ŞAMPİYONU GÖR", sub: "Macera devam ediyor", icon: Icons.arrow_forward, color: const Color(0xFFF57C00),
          )),
      ]),
    ));
  }

  Widget _resultsView() {
    var sorted = List<String>.from(activePlayerIds)..sort((a, b) => (cumulativeScores[b] ?? 0).compareTo(cumulativeScores[a] ?? 0));
    int maxScore = cumulativeScores.values.isEmpty ? 0 : cumulativeScores.values.reduce(max);
    List<String> champions = cumulativeScores.entries.where((e) => e.value == maxScore).map((e) => e.key).toList();
    bool isDraw = champions.length > 1;
    String champText = isDraw ? "BÜYÜK DOSTLUK (BERABERE)" : (champions.first == widget.playerId ? "SENSİN" : (widget.connectedPlayers[champions.first]?['name'] ?? "Oyuncu")).toUpperCase();
    return Scaffold(
      body: Stack(children: [
        _buildAtmosphere(),
        SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(isDraw ? Icons.auto_awesome : Icons.face_retouching_natural, size: 100, color: const Color(0xFFDAA520), shadows: const [Shadow(color: Color(0xFFB8860B), blurRadius: 20)]),
            Text(isDraw ? "DOSTLUK KAZANDI" : "ORMANIN EN ZEKİSİ", style: const TextStyle(color: Color(0xFFE6F0E0), fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 4)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(champText, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 15)]))),
            const SizedBox(height: 30),
            _buildWoodCard(color: Colors.black54, child: Container(width: 280, padding: const EdgeInsets.all(15), child: Column(children: [
                  ...sorted.map((pid) {
                    bool isChamp = champions.contains(pid);
                    return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(pid == widget.playerId ? "SEN" : (widget.connectedPlayers[pid]?['name'] ?? "Bot"), style: TextStyle(color: isChamp ? const Color(0xFFDAA520) : Colors.white70, fontWeight: isChamp ? FontWeight.bold : FontWeight.normal)),
                        Text("${cumulativeScores[pid]} Puan", style: TextStyle(color: isChamp ? const Color(0xFFDAA520) : Colors.white, fontWeight: FontWeight.w900)),
                      ]));
                  }),
                ]))),
            const SizedBox(height: 40),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 50), child: _actionBtnWood(onPressed: () => Navigator.pop(context), label: "ANA MENÜ", sub: "Yeni maceralara atıl", icon: Icons.home, color: const Color(0xFF1A2B1E))),
          ])),
        Align(alignment: Alignment.topCenter, child: IgnorePointer(child: ConfettiWidget(confettiController: _fireworkCtrl, blastDirectionality: BlastDirectionality.explosive, numberOfParticles: 30, colors: const [Color(0xFFDAA520), Colors.amber, Colors.white, Color(0xFF00FA9A)]))),
      ]),
    );
  }

  Widget _wheelView() {
    bool canSpin = widget.isHost;
    return Scaffold(
      body: Container(
        decoration: widget.initialTheme.decoration,
        child: Stack(children: [
          Center(child: ConfettiWidget(confettiController: _confettiCtrl, blastDirectionality: BlastDirectionality.explosive)),
          // Küçük ekranlarda düğmeler ekran dışında kalmasın diye kaydırılabilir
          Center(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(vertical: 24), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text("TUR ${widget.currentRound}", style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white70)),
            const SizedBox(height: 10),
            Text(canSpin ? "ÇARKİFELEĞİ ÇEVİRİN!" : "YÖNETİCİ ÇARKLIYOR...", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1)),
            const SizedBox(height: 40),
            Stack(alignment: Alignment.topCenter, children: [
              Transform.rotate(angle: _wheelRotation * pi / 180, child: CustomPaint(size: const Size(320, 320), painter: WheelPainter(items: wheelItems))),
              const Icon(Icons.arrow_drop_down, color: Color(0xFFDAA520), size: 60),
            ]),
            const SizedBox(height: 30),
            if (_lastResult != null) Text("HARF: $_lastResult", style: const TextStyle(fontSize: 60, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(blurRadius: 15, color: Color(0xFFDAA520))])),
            const SizedBox(height: 40),
            if (canSpin && !_isSpinning) Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(alignment: WrapAlignment.center, spacing: 15, runSpacing: 10, children: [
                ElevatedButton.icon(onPressed: _spinWheel, icon: const Icon(Icons.refresh), label: Text(_lastResult == null ? "ÇEVİR" : "TEKRAR ÇEVİR"), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDAA520), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))),
                ElevatedButton.icon(onPressed: _selectLetterManually, icon: const Icon(Icons.touch_app), label: const Text("HARF SEÇ"), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5C6B3C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))),
                if (_lastResult is String) ElevatedButton.icon(onPressed: _startWritingPhase, icon: const Icon(Icons.play_arrow), label: const Text("DEVAM ET"), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12))),
              ]),
            ),
          ]))),
        ]),
      ),
    );
  }
}

Widget _maybeBlur(bool blur, Widget child) =>
    blur ? BackdropFilter(filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: child) : child;

class _Firefly extends StatefulWidget {
  const _Firefly();
  @override
  State<_Firefly> createState() => _FireflyState();
}

class _FireflyState extends State<_Firefly> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  final Random _rng = Random();
  // Konum ekran boyutuna göre (-1..1). Hafif bir süzülme hareketi yapar.
  late final double _x = _rng.nextDouble() * 2 - 1, _y = _rng.nextDouble() * 2 - 1;
  late final double _dx = (_rng.nextDouble() * 2 - 1) * 0.08, _dy = (_rng.nextDouble() * 2 - 1) * 0.08;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: Duration(seconds: 5 + _rng.nextInt(5)))..repeat(reverse: true);
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    // setState yok: sadece bu küçük nokta yeniden çizilir (RepaintBoundary)
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, child) => Align(alignment: Alignment(_x + _dx * _ctrl.value, _y + _dy * _ctrl.value), child: child),
            child: FadeTransition(
              opacity: _ctrl,
              child: Container(width: 4, height: 4, decoration: const BoxDecoration(color: Color(0xFFDAA520), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0xFFDAA520), blurRadius: 10, spreadRadius: 2)])),
            ),
          ),
        ),
      ),
    );
  }
}

class WheelPainter extends CustomPainter {
  final List<dynamic> items;
  WheelPainter({required this.items});
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final segmentAngle = (2 * pi) / items.length;
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < items.length; i++) {
      paint.color = i % 2 == 0 ? const Color(0xFF1A2B1E) : const Color(0xFF334B2D);
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), i * segmentAngle, segmentAngle, true, paint);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * segmentAngle + segmentAngle / 2);
      final textPainter = TextPainter(text: TextSpan(text: items[i].toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)), textDirection: TextDirection.ltr)..layout();
      textPainter.paint(canvas, Offset(radius * 0.7, -textPainter.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(center, 15, Paint()..color = Colors.white24);
    canvas.drawCircle(center, 10, Paint()..color = const Color(0xFFDAA520));
  }
  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
