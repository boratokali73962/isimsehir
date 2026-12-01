// Oyun kurallarının testleri (harf karşılaştırma, puanlama, bot cevapları).
// Çalıştırmak için: flutter test

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:isim_sehir/game/scoring.dart';

void main() {
  group('trNormalize (Türkçe harfler)', () {
    test('İ küçük i olur, I küçük ı olur', () {
      expect(trNormalize('İzmir'), 'izmir');
      expect(trNormalize('IĞDIR'), 'ığdır');
    });
    test('boşluklar silinir', () {
      expect(trNormalize('  Ankara '), 'ankara');
    });
    test('farklı yazımlar aynı sonucu verir', () {
      expect(trNormalize('İSTANBUL'), trNormalize('istanbul'));
      expect(trNormalize('ISPARTA'), trNormalize('ısparta'));
    });
  });

  group('calculateCategoryScores (puanlama)', () {
    Map<String, Map<String, int>> score(Map<String, Map<String, String>> answers, String letter, {List<String> cats = const ['Şehir']}) =>
        calculateCategoryScores(playerIds: answers.keys.toList(), categories: cats, answers: answers, letter: letter);

    test('tek geçerli cevap 20 puan alır', () {
      final s = score({'a': {'Şehir': 'Adana'}, 'b': {'Şehir': ''}}, 'A');
      expect(s['a']!['Şehir'], 20);
      expect(s['b']!['Şehir'], 0);
    });
    test('farklı geçerli cevaplar 10 puan alır', () {
      final s = score({'a': {'Şehir': 'Adana'}, 'b': {'Şehir': 'Ankara'}}, 'A');
      expect(s['a']!['Şehir'], 10);
      expect(s['b']!['Şehir'], 10);
    });
    test('aynı cevap 5 puan alır (büyük/küçük harf fark etmez)', () {
      final s = score({'a': {'Şehir': 'Ankara'}, 'b': {'Şehir': 'ANKARA '}, 'c': {'Şehir': 'Adana'}}, 'A');
      expect(s['a']!['Şehir'], 5);
      expect(s['b']!['Şehir'], 5);
      expect(s['c']!['Şehir'], 10);
    });
    test('yanlış harfle başlayan cevap 0 puan alır', () {
      final s = score({'a': {'Şehir': 'Bursa'}, 'b': {'Şehir': 'Adana'}}, 'A');
      expect(s['a']!['Şehir'], 0);
      expect(s['b']!['Şehir'], 20);
    });
    test('İ harfinde küçük harfle yazılan "izmir" geçerlidir', () {
      final s = score({'a': {'Şehir': 'izmir'}, 'b': {'Şehir': 'İstanbul'}}, 'İ');
      expect(s['a']!['Şehir'], 10);
      expect(s['b']!['Şehir'], 10);
    });
    test('I harfinde "İnci" geçersiz, "ılgaz" geçerlidir', () {
      final s = score({'a': {'İsim': 'İnci'}, 'b': {'İsim': 'ılgaz'}}, 'I', cats: ['İsim']);
      expect(s['a']!['İsim'], 0);
      expect(s['b']!['İsim'], 20);
    });
    test('cevap göndermeyen oyuncu 0 puan alır', () {
      final s = calculateCategoryScores(playerIds: ['a', 'b'], categories: ['Şehir'], answers: {'a': {'Şehir': 'Adana'}}, letter: 'A');
      expect(s['b']!['Şehir'], 0);
      expect(s['a']!['Şehir'], 20);
    });
  });

  group('pickBotAnswer (bot cevapları)', () {
    test('bot cevabı her zaman doğru harfle başlar', () {
      final rng = Random(1);
      for (final cat in botWordBank.keys) {
        for (final letter in 'ABCÇDEFGHIİJKLMNOÖPRSŞTUÜVYZ'.split('')) {
          final a = pickBotAnswer(cat, letter, rng);
          if (a.isNotEmpty) expect(trNormalize(a).startsWith(trNormalize(letter)), isTrue, reason: '$cat / $letter → $a');
        }
      }
    });
    test('bilinmeyen kategori ya da harf için bot boş bırakır', () {
      expect(pickBotAnswer('Dizi Karakteri', 'A', Random(1)), '');
      expect(pickBotAnswer('Şehir', 'Ğ', Random(1)), '');
    });
    test('varsayılan 10 kategorinin hepsi için kelime listesi var', () {
      for (final cat in ['İsim', 'Şehir', 'Hayvan', 'Bitki', 'Eşya', 'Ülke', 'Yemek', 'Renk', 'Ünlü', 'İş/Meslek']) {
        expect(botWordBank[cat], isNotEmpty, reason: cat);
      }
    });
  });
}
