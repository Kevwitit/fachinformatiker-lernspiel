import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fachinformatiker_lernspiel/data/calc_questions.dart';
import 'package:fachinformatiker_lernspiel/data/leaderboard.dart';
import 'package:fachinformatiker_lernspiel/data/question_bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Richtige Antwort ist nicht erkennbar länger als die falschen', () {
    final raw = File('assets/questions/fragen.json').readAsStringSync();
    final qs = QuestionBank.parse(raw);
    var longest = 0;
    for (final q in qs) {
      final r = q.richtig.length;
      final tol = max(4, 0.25 * r);
      final similar = q.falsch.where((f) => f.length >= r - tol).length;
      expect(similar, greaterThanOrEqualTo(2),
          reason: 'Falschantworten zu kurz: ${q.frage}');
      expect(r, lessThanOrEqualTo(44), reason: 'Antwort passt nicht aufs Tor: ${q.frage}');
      if (q.falsch.every((f) => f.length < r)) longest++;
    }
    // Zufall wäre bei 4 Antworten ca. 25 %
    expect(longest / qs.length, lessThan(0.35));
  });

  test('Lernkarten laufen nicht mehr im Rennen mit', () {
    final builtIn = QuestionBank.parse(File('assets/questions/fragen.json').readAsStringSync());
    final (cards, cardQs) =
        QuestionBank.parseCards(File('assets/questions/lernkarten.json').readAsStringSync());
    final bank = QuestionBank(builtIn, const [], cards, cardQs);
    expect(bank.all.length, builtIn.length);
    expect(bank.all.any((q) => q.isCard), isFalse);
    expect(bank.cardsFor(null), isNotEmpty, reason: 'Lernkarten-Modus bleibt');
  });

  test('Rechenaufgaben sind gültig', () {
    final gen = CalcGenerator(Random(42));
    for (final type in CalcGenerator.types.keys) {
      for (var i = 0; i < 300; i++) {
        final q = gen.build(type);
        expect(q.falsch.length, 3, reason: '$type: ${q.frage}');
        expect(q.falsch.toSet().length, 3, reason: '$type doppelt: ${q.falsch}');
        expect(q.falsch, isNot(contains(q.richtig)), reason: '$type: ${q.frage}');
        for (final a in [q.richtig, ...q.falsch]) {
          expect(a.length, lessThanOrEqualTo(44), reason: '$type: $a');
          expect(a, isNot(contains('NaN')));
          expect(a, isNot(contains('Infinity')));
        }
        expect(q.source, 'rechnen');
        expect(q.id, CalcGenerator.statKey(type));
      }
    }
    expect(gen.generate(60).length, 60);
  });

  test('Subnetting rechnet richtig', () {
    final gen = CalcGenerator(Random(7));
    for (var i = 0; i < 200; i++) {
      final q = gen.build('hosts');
      final p = int.parse(RegExp(r'/(\d+)').firstMatch(q.frage)!.group(1)!);
      expect(q.richtig, CalcGenerator.de(pow(2, 32 - p).toInt() - 2));
    }
    for (var i = 0; i < 200; i++) {
      final q = gen.build('netz');
      final m = RegExp(r'von ([\d.]+)/(\d+)').firstMatch(q.frage)!;
      final addr = CalcGenerator.parseIp(m.group(1)!);
      final net = addr & CalcGenerator.maskOf(int.parse(m.group(2)!));
      expect(q.richtig, CalcGenerator.ip(net));
    }
    expect(CalcGenerator.ip(CalcGenerator.maskOf(26)), '255.255.255.192');
    expect(CalcGenerator.ip(CalcGenerator.maskOf(20)), '255.255.240.0');
  });

  test('Deutsche Zahlenformatierung', () {
    expect(CalcGenerator.de(1022), '1.022');
    expect(CalcGenerator.de(65534), '65.534');
    expect(CalcGenerator.de(6.2208), '6,22');
    expect(CalcGenerator.de(80.0), '80');
    expect(CalcGenerator.de(95.2, trim: false), '95,20');
    expect(CalcGenerator.de(1190.0, trim: false), '1.190,00');
  });

  test('Spitznamen werden geprüft', () {
    expect(Leaderboard.validate('Kev'), isNull);
    expect(Leaderboard.validate('Ömer Ç.'), isNull);
    expect(Leaderboard.validate('A'), isNotNull);
    expect(Leaderboard.validate('a' * 17), isNotNull);
    expect(Leaderboard.validate('<script>'), isNotNull);
    expect(Leaderboard.validate('kev@mail.de'), isNotNull);
  });

  test('Ranglisten-Antwort wird gelesen', () {
    final body = jsonEncode({
      'total': 2,
      'top': [
        {'rank': 1, 'name': 'Lena', 'score': 3400, 'mode': 'mix', 'ts': 1, 'me': false},
        {'rank': 2, 'name': 'Kev', 'score': 1200, 'mode': 'ap1', 'ts': 2, 'me': true},
      ],
      'me': {'rank': 2, 'name': 'Kev', 'score': 1200, 'mode': 'ap1', 'ts': 2, 'me': true},
    });
    final e = (jsonDecode(body)['top'] as List<dynamic>)
        .map((x) => LbEntry.fromJson(x as Map<String, dynamic>))
        .toList();
    expect(e.first.name, 'Lena');
    expect(e.last.me, isTrue);
  });
}
