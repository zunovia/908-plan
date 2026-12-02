// ストア文（Play の上限・文面ルール）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _langs = ['ja-JP', 'en-US', 'es-ES', 'pt-BR'];

const _banned = <String, List<String>>{
  'ja-JP': ['浄化', 'クリーニング', 'オポノポノ', 'SITH', 'ハワイ'],
  'en-US': ['cleanse', 'cleansing', 'cleaning', 'purif', 'oponopono', 'SITH', 'Hawai'],
  'es-ES': ['limpieza', 'purific', 'oponopono', 'SITH', 'Hawái', 'hawaiano', 'hawaiana'],
  'pt-BR': ['limpeza', 'purific', 'oponopono', 'SITH', 'Havaí', 'havaiano', 'havaiana'],
};

String _read(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');

void main() {
  test('1.3.2 release notes: 4 languages, within 500 characters, no banned words, no "AI"', () {
    for (final l in _langs) {
      final text = _read('store/release-notes/1.3.2/$l.txt').trim();
      expect(text, isNotEmpty, reason: l);
      expect(text.runes.length, lessThanOrEqualTo(500), reason: l);
      for (final w in _banned[l]!) {
        expect(text.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '$l: $w');
      }
      expect(RegExp(r'AI|IA').hasMatch(text), isFalse, reason: '$l mentions AI');
    }
  });

  test('1.3.1 release notes: 4 languages, within 500 characters, no banned words, no "AI"', () {
    for (final l in _langs) {
      final text = _read('store/release-notes/1.3.1/$l.txt').trim();
      expect(text, isNotEmpty, reason: l);
      expect(text.runes.length, lessThanOrEqualTo(500), reason: l);
      for (final w in _banned[l]!) {
        expect(text.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '$l: $w');
      }
      expect(RegExp(r'AI|IA').hasMatch(text), isFalse, reason: '$l mentions AI');
    }
  });

  test('1.3.0 release notes: 4 languages, within 500 characters, no banned words, no "AI"', () {
    for (final l in _langs) {
      final text = _read('store/release-notes/1.3.0/$l.txt').trim();
      expect(text, isNotEmpty, reason: l);
      expect(text.runes.length, lessThanOrEqualTo(500), reason: l);
      for (final w in _banned[l]!) {
        expect(text.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '$l: $w');
      }
      expect(RegExp(r'\bAI\b|\bIA\b').hasMatch(text), isFalse, reason: '$l mentions AI');
    }
  });

  test('store descriptions: Play limits (full 4000, short 80), no banned words, mention notes', () {
    for (final l in _langs) {
      final full = _read('store/metadata/$l/full_description.txt');
      final short = _read('store/metadata/$l/short_description.txt').trim();
      expect(full.runes.length, lessThanOrEqualTo(4000), reason: l);
      expect(short.runes.length, lessThanOrEqualTo(80), reason: l);
      for (final w in _banned[l]!) {
        expect(full.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '$l full: $w');
        expect(short.toLowerCase().contains(w.toLowerCase()), isFalse, reason: '$l short: $w');
      }
    }
    expect(_read('store/metadata/ja-JP/full_description.txt'), contains('メモとフォルダ'));
    expect(_read('store/metadata/en-US/full_description.txt'), contains('NOTES AND FOLDERS'));
    expect(_read('store/metadata/es-ES/full_description.txt'), contains('NOTAS Y CARPETAS'));
    expect(_read('store/metadata/pt-BR/full_description.txt'), contains('NOTAS E PASTAS'));
  });

  test('the pubspec version is 1.3.2+20', () {
    expect(RegExp(r'^version: 1\.3\.2\+20$', multiLine: true).hasMatch(_read('pubspec.yaml')), isTrue);
  });
}
