import 'dart:math';

/// Oyunun ekrandan bağımsız kuralları: harf karşılaştırma, puanlama ve bot cevapları.
/// Bu dosyadaki her şey test/widget_test.dart içinde test edilir.

/// Türkçe harfleri doğru küçültür (İ→i, I→ı) ve baştaki/sondaki boşlukları siler.
String trNormalize(String s) =>
    s.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Bir turun kategori puanlarını hesaplar: oyuncu → kategori → puan.
///
/// Kurallar (her kategori için ayrı):
/// - Boş ya da harfle başlamayan cevap: 0
/// - O kategoride geçerli cevap veren tek kişiysen: 20
/// - Cevabın kimseninkiyle aynı değilse: 10
/// - Cevabın başkasıyla aynıysa: 5
/// Büyük/küçük harf, İ/ı farkı ve baştaki/sondaki boşluklar önemsenmez.
Map<String, Map<String, int>> calculateCategoryScores({
  required List<String> playerIds,
  required List<String> categories,
  required Map<String, Map<String, String>> answers,
  required String letter,
}) {
  final scores = {for (var pid in playerIds) pid: <String, int>{}};
  final l = trNormalize(letter);
  for (var cat in categories) {
    final Map<String, List<String>> groups = {};
    int valid = 0;
    for (var pid in playerIds) {
      final a = trNormalize(answers[pid]?[cat] ?? "");
      if (a.isNotEmpty && a.startsWith(l)) {
        groups.putIfAbsent(a, () => []).add(pid);
        valid++;
      } else {
        scores[pid]![cat] = 0;
      }
    }
    for (var g in groups.values) {
      final points = valid == 1 ? 20 : (g.length == 1 ? 10 : 5);
      for (var pid in g) {
        scores[pid]![cat] = points;
      }
    }
  }
  return scores;
}

/// Botun bir kategori için cevabı: kelime listesinden harfe uyan rastgele bir kelime,
/// uygun kelime yoksa boş metin.
String pickBotAnswer(String category, String letter, Random rng) {
  final l = trNormalize(letter);
  final options = botWordBank[category]?.where((w) => trNormalize(w).startsWith(l)).toList() ?? const <String>[];
  return options.isEmpty ? "" : options[rng.nextInt(options.length)];
}

// Botların kullandığı kelime listesi. Yeni kelime eklemek için ilgili listeye eklemen yeterli.
const Map<String, List<String>> botWordBank = {
  'İsim': ['Ali', 'Ayşe', 'Ahmet', 'Bahar', 'Burak', 'Cem', 'Ceren', 'Çağla', 'Çetin', 'Deniz', 'Derya', 'Emre', 'Elif', 'Fatma', 'Furkan', 'Gül', 'Gökhan', 'Hakan', 'Hande', 'Irmak', 'Işıl', 'İpek', 'İbrahim', 'Jale', 'Kemal', 'Kübra', 'Leyla', 'Levent', 'Mehmet', 'Merve', 'Nazlı', 'Necati', 'Oğuz', 'Özge', 'Ömer', 'Pınar', 'Rıza', 'Rana', 'Selin', 'Serkan', 'Şule', 'Şahin', 'Tolga', 'Tuba', 'Umut', 'Ufuk', 'Ümit', 'Ülkü', 'Volkan', 'Vildan', 'Yusuf', 'Yasemin', 'Zeynep', 'Zafer'],
  'Şehir': ['Adana', 'Ankara', 'Antalya', 'Aydın', 'Bursa', 'Balıkesir', 'Bolu', 'Çorum', 'Çanakkale', 'Çankırı', 'Denizli', 'Diyarbakır', 'Düzce', 'Edirne', 'Erzurum', 'Eskişehir', 'Giresun', 'Gaziantep', 'Hatay', 'Hakkari', 'Isparta', 'Iğdır', 'İzmir', 'İstanbul', 'Kayseri', 'Konya', 'Kars', 'Malatya', 'Manisa', 'Mardin', 'Niğde', 'Nevşehir', 'Ordu', 'Osmaniye', 'Rize', 'Samsun', 'Sinop', 'Sivas', 'Şanlıurfa', 'Şırnak', 'Tokat', 'Trabzon', 'Uşak', 'Van', 'Yozgat', 'Yalova', 'Zonguldak'],
  'Ülke': ['Almanya', 'Arjantin', 'Avusturya', 'Belçika', 'Brezilya', 'Bulgaristan', 'Cezayir', 'Çin', 'Çad', 'Danimarka', 'Ekvador', 'Estonya', 'Fransa', 'Finlandiya', 'Gürcistan', 'Gana', 'Hollanda', 'Hindistan', 'Irak', 'İran', 'İtalya', 'İspanya', 'İsveç', 'Japonya', 'Jamaika', 'Kanada', 'Küba', 'Letonya', 'Lübnan', 'Meksika', 'Mısır', 'Norveç', 'Nijerya', 'Özbekistan', 'Pakistan', 'Peru', 'Romanya', 'Rusya', 'Suriye', 'Sudan', 'Şili', 'Tunus', 'Türkiye', 'Ukrayna', 'Uruguay', 'Ürdün', 'Venezuela', 'Vietnam', 'Yunanistan', 'Yemen', 'Zambiya', 'Zimbabve'],
  'Hayvan': ['Aslan', 'Ayı', 'Balina', 'Baykuş', 'Ceylan', 'Civciv', 'Çakal', 'Çita', 'Deve', 'Dinozor', 'Eşek', 'Engerek', 'Fil', 'Flamingo', 'Geyik', 'Goril', 'Horoz', 'Hindi', 'Istakoz', 'İnek', 'İguana', 'Jaguar', 'Kedi', 'Köpek', 'Kartal', 'Leylek', 'Lama', 'Maymun', 'Martı', 'Ornitorenk', 'Öküz', 'Ördek', 'Panda', 'Penguen', 'Rakun', 'Sincap', 'Serçe', 'Şahin', 'Şempanze', 'Tavşan', 'Tilki', 'Uskumru', 'Vaşak', 'Yılan', 'Yunus', 'Zürafa', 'Zebra'],
  'Bitki': ['Ardıç', 'Akasya', 'Begonya', 'Biber', 'Ceviz', 'Çam', 'Çınar', 'Defne', 'Domates', 'Elma', 'Eğrelti', 'Fesleğen', 'Fındık', 'Gül', 'Gelincik', 'Hanımeli', 'Havuç', 'Ihlamur', 'Isırgan', 'Ispanak', 'İncir', 'Kaktüs', 'Kavak', 'Lale', 'Lavanta', 'Menekşe', 'Maydanoz', 'Nane', 'Nergis', 'Orkide', 'Ortanca', 'Ökseotu', 'Papatya', 'Pırasa', 'Reyhan', 'Sarmaşık', 'Söğüt', 'Şakayık', 'Şebboy', 'Turp', 'Tere', 'Üzüm', 'Vişne', 'Yasemin', 'Zambak', 'Zeytin'],
  'Eşya': ['Askı', 'Ayna', 'Bardak', 'Battaniye', 'Cetvel', 'Cüzdan', 'Çanta', 'Çatal', 'Dolap', 'Defter', 'Eldiven', 'Fincan', 'Fırça', 'Gözlük', 'Halı', 'Havlu', 'Isıtıcı', 'İğne', 'İp', 'Jilet', 'Kalem', 'Kaşık', 'Koltuk', 'Lamba', 'Leğen', 'Masa', 'Makas', 'Nevresim', 'Oklava', 'Önlük', 'Perde', 'Priz', 'Raf', 'Radyo', 'Sandalye', 'Saat', 'Şemsiye', 'Şişe', 'Tabak', 'Tava', 'Tencere', 'Uçurtma', 'Ütü', 'Vazo', 'Valiz', 'Yastık', 'Yorgan', 'Zil', 'Zımba'],
  'Yemek': ['Aşure', 'Ayran aşı', 'Baklava', 'Börek', 'Cacık', 'Çorba', 'Dolma', 'Döner', 'Ezogelin', 'Etli ekmek', 'Fasulye', 'Gözleme', 'Güveç', 'Helva', 'Hünkar beğendi', 'Islama köfte', 'İmambayıldı', 'İskender', 'İçli köfte', 'Kebap', 'Kumpir', 'Lahmacun', 'Lokma', 'Mantı', 'Menemen', 'Nohut', 'Omlet', 'Pilav', 'Pide', 'Revani', 'Sarma', 'Simit', 'Şiş kebap', 'Şakşuka', 'Tantuni', 'Tarhana', 'Un helvası', 'Üzüm hoşafı', 'Vişne reçeli', 'Yaprak sarma', 'Yayla çorbası', 'Zeytinyağlı'],
  'Renk': ['Ak', 'Al', 'Bej', 'Bordo', 'Beyaz', 'Camgöbeği', 'Çivit', 'Eflatun', 'Fuşya', 'Füme', 'Gri', 'Haki', 'Hardal', 'İndigo', 'Kahverengi', 'Kırmızı', 'Krem', 'Lacivert', 'Leylak', 'Mavi', 'Mor', 'Mürdüm', 'Nar çiçeği', 'Ördekbaşı', 'Pembe', 'Sarı', 'Siyah', 'Şarap', 'Turuncu', 'Turkuaz', 'Vişne', 'Yeşil', 'Zümrüt'],
  'Ünlü': ['Atatürk', 'Ajda Pekkan', 'Barış Manço', 'Bülent Ersoy', 'Cem Yılmaz', 'Cüneyt Arkın', 'Çağatay Ulusoy', 'Demet Akalın', 'Ebru Gündeş', 'Fatih Terim', 'Gülşen', 'Hande Yener', 'İbrahim Tatlıses', 'Kemal Sunal', 'Kıvanç Tatlıtuğ', 'Mustafa Sandal', 'Müslüm Gürses', 'Nazım Hikmet', 'Orhan Pamuk', 'Özcan Deniz', 'Sezen Aksu', 'Şener Şen', 'Tarkan', 'Ümit Besen', 'Yılmaz Güney', 'Zeki Müren'],
  'İş/Meslek': ['Aşçı', 'Avukat', 'Bakkal', 'Berber', 'Cerrah', 'Çiftçi', 'Çoban', 'Doktor', 'Dişçi', 'Eczacı', 'Elektrikçi', 'Fırıncı', 'Fotoğrafçı', 'Garson', 'Gazeteci', 'Hemşire', 'Hakim', 'İtfaiyeci', 'İmam', 'İşçi', 'Jokey', 'Jeolog', 'Kasap', 'Kaptan', 'Mühendis', 'Marangoz', 'Noter', 'Öğretmen', 'Oyuncu', 'Pilot', 'Polis', 'Ressam', 'Rehber', 'Saatçi', 'Şoför', 'Tamirci', 'Terzi', 'Usta', 'Ütücü', 'Veteriner', 'Vali', 'Yazar', 'Zabıta'],
};
