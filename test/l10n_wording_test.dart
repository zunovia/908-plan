// Wording rules for the strings shown to users (all four languages).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String lang) =>
    json.decode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

void main() {
  const langs = ['ja', 'en', 'es', 'pt'];

  // Words that must not appear on screen or in notifications. The origin note
  // (a credit line saying the idea comes from a Hawaiian tradition) is the one
  // known exception: it names the tradition, never the language or the method.
  const banned = <String, List<String>>{
    'ja': ['浄化', 'クリーニング', 'オポノポノ', 'SITH', 'ハワイ語'],
    'en': ['cleanse', 'cleansing', 'cleaning', 'purif', 'oponopono', 'SITH', 'Hawaiian language'],
    'es': ['limpieza', 'purific', 'oponopono', 'SITH', 'idioma hawaiano', 'lengua hawaiana'],
    'pt': ['limpeza', 'purific', 'oponopono', 'SITH', 'idioma havaiano', 'língua havaiana'],
  };

  test('no banned words in any user-facing string', () {
    final hits = <String>[];
    for (final lang in langs) {
      for (final e in _arb(lang).entries) {
        final v = e.value;
        if (v is! String || e.key.startsWith('@')) continue;
        for (final w in banned[lang]!) {
          if (v.toLowerCase().contains(w.toLowerCase())) hits.add('$lang ${e.key}: $w');
        }
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the unused AI disclosure string is gone from every language', () {
    for (final lang in langs) {
      expect(_arb(lang).containsKey('rel_chat_ai_disclosure_short'), isFalse, reason: lang);
    }
  });

  test('the chat is called "talk from your feelings" and no longer 対話 in the labels', () {
    final ja = _arb('ja');
    expect(ja['rel_nav_tab_chat'], '気持ちから話す');
    expect(ja['rel_chat_title'], '気持ちから話す');
    expect(_arb('en')['rel_chat_title'], 'Talk it through');
    expect(_arb('es')['rel_chat_title'], 'Hablar desde lo que sientes');
    expect(_arb('pt')['rel_chat_title'], 'Falar a partir do que sente');
    expect(ja['rel_vx_intro_on_device'] as String, isNot(contains('対話は')));
  });

  test('the let-go records title differs from the bottom tab "記録"', () {
    final ja = _arb('ja');
    expect(ja['rel_records_title'], '手放した記録');
    expect(ja['rel_records_title'], isNot(ja['nav_history']));
  });

  test('terms: updated 2026-12-02 and mention Let go and Notes stay on the device', () {
    const dates = {
      'ja': '2026年12月2日',
      'en': 'December 2, 2026',
      'es': '2 de diciembre de 2026',
      'pt': '2 de dezembro de 2026',
    };
    for (final lang in langs) {
      final terms = _arb(lang)['terms_body'] as String;
      expect(terms, contains(dates[lang]!), reason: lang);
      final onDevice = switch (lang) {
        'ja' => '端末内に保存され、外部に送信されません',
        'en' => 'stored on your device and are not sent anywhere',
        'es' => 'se guardan en tu dispositivo y no se envían a ningún sitio',
        _ => 'ficam salvos no seu aparelho e não são enviados a lugar nenhum',
      };
      // One sentence for Let go and one for Notes.
      expect(onDevice.allMatches(terms).length, 2, reason: lang);
    }
  });

  test('all four languages have the same keys', () {
    Set<String> keys(String lang) => _arb(lang).keys.where((k) => !k.startsWith('@')).toSet();
    final base = keys('ja');
    for (final lang in langs.skip(1)) {
      expect(keys(lang), base, reason: lang);
    }
  });
}
