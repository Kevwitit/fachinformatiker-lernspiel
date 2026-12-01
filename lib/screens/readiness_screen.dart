import 'package:flutter/material.dart';

import '../data/calc_questions.dart';
import '../data/progress.dart';
import '../data/question_bank.dart';
import '../ui.dart';

/// Was der Spieler aus der Prüfungsreife heraus starten möchte.
class PracticeRequest {
  PracticeRequest({this.exam, this.topics = const {}, this.calc = false});
  final String? exam;
  final Set<String> topics;
  final bool calc;
}

/// Wert eines Themas für die Prüfungsreife.
class TopicReadiness {
  TopicReadiness(this.exam, this.topic, this.total, this.seen, this.mastered, this.correct, this.wrong);
  final String exam;
  final String topic;
  final int total;
  final int seen;
  final int mastered;
  final int correct;
  final int wrong;

  /// 0–100: Anteil gemeisterter Fragen.
  int get percent => total == 0 ? 0 : (100 * mastered / total).round();

  double get accuracy => correct + wrong == 0 ? 0 : correct / (correct + wrong);

  static List<TopicReadiness> compute(QuestionBank bank, Progress p, String exam) {
    final byTopic = <String, List<Question>>{};
    for (final q in bank.forExam(exam)) {
      byTopic.putIfAbsent(q.thema, () => []).add(q);
    }
    final out = <TopicReadiness>[];
    byTopic.forEach((topic, qs) {
      var seen = 0, mastered = 0, c = 0, w = 0;
      for (final q in qs) {
        final (qc, qw) = p.statOf(q);
        if (qc + qw > 0) seen++;
        if (p.isMastered(q)) mastered++;
        c += qc;
        w += qw;
      }
      out.add(TopicReadiness(exam, topic, qs.length, seen, mastered, c, w));
    });
    out.sort((a, b) => a.percent.compareTo(b.percent));
    return out;
  }
}

class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({super.key, required this.bank, required this.progress});
  final QuestionBank bank;
  final Progress progress;

  @override
  State<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends State<ReadinessScreen> {
  String _exam = 'AP1';

  Color _color(int pct) => pct >= 75 ? kGood : (pct >= 40 ? kGold : kBad);

  @override
  Widget build(BuildContext context) {
    final list = TopicReadiness.compute(widget.bank, widget.progress, _exam);
    final total = list.fold<int>(0, (a, t) => a + t.total);
    final mastered = list.fold<int>(0, (a, t) => a + t.mastered);
    final overall = total == 0 ? 0 : (100 * mastered / total).round();
    final weakest = list.where((t) => t.percent < 75).take(3).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prüfungsreife'),
        backgroundColor: const Color(0xFF141826),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'AP1', label: Text('AP1')),
                ButtonSegment(value: 'AP2', label: Text('AP2')),
              ],
              selected: {_exam},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _exam = v.first),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Row(children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: overall / 100,
                        strokeWidth: 8,
                        color: _color(overall),
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    Text('$overall %', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$_exam: $mastered von $total Fragen gemeistert',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    const SizedBox(height: 4),
                    const Text(
                      'Gemeistert = mindestens 2× richtig und öfter richtig als falsch. '
                      'Rot unter 40 %, gelb bis 75 %, grün ab 75 %.',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ]),
                ),
              ]),
            ),
            if (weakest.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  PracticeRequest(exam: _exam, topics: weakest.map((t) => t.topic).toSet()),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Schwächste Themen üben: ${weakest.map((t) => t.topic).join(', ')}',
                    textAlign: TextAlign.center),
              ),
            ],
            const SizedBox(height: 16),
            for (final t in list) _row(t),
            if (_exam == 'AP1') ...[
              const SizedBox(height: 20),
              const Text('Rechnen (Trefferquote)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: kAccent)),
              const SizedBox(height: 8),
              for (final e in CalcGenerator.types.entries) _calcRow(e.key, e.value),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, PracticeRequest(calc: true)),
                icon: const Icon(Icons.calculate),
                label: const Text('Rechentraining starten'),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _bar(double value, Color color) => ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 9,
          color: color,
          backgroundColor: Colors.white12,
        ),
      );

  Widget _row(TopicReadiness t) {
    final col = _color(t.percent);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFF1A1F33), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t.topic, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          Text('${t.percent} %', style: TextStyle(fontWeight: FontWeight.w900, color: col, fontSize: 16)),
        ]),
        const SizedBox(height: 6),
        _bar(t.percent / 100, col),
        const SizedBox(height: 4),
        Text(
          '${t.mastered}/${t.total} gemeistert · ${t.seen} gesehen'
          '${t.correct + t.wrong > 0 ? ' · ${(t.accuracy * 100).round()} % richtig' : ''}',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ]),
    );
  }

  Widget _calcRow(String type, String label) {
    final (c, w) = widget.progress.statById(CalcGenerator.statKey(type));
    final n = c + w;
    final pct = n == 0 ? 0 : (100 * c / n).round();
    final col = n == 0 ? Colors.white24 : _color(pct);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(width: 170, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        Expanded(child: _bar(n == 0 ? 0 : c / n, col)),
        SizedBox(
          width: 90,
          child: Text(n == 0 ? 'noch nicht' : '$pct % ($n×)',
              textAlign: TextAlign.right, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ),
      ]),
    );
  }
}
