import 'dart:async';

import 'package:flutter/material.dart';

import '../data/leaderboard.dart';
import '../ui.dart';

/// Fragt nach dem Spitznamen für die Rangliste.
/// Gibt true zurück, wenn ein Name gespeichert wurde.
Future<bool> askPlayerName(BuildContext context, {bool firstStart = false}) async {
  final lb = Leaderboard.instance;
  final ctrl = TextEditingController(text: lb.name ?? '');
  String? error;
  var busy = false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: !firstStart,
    builder: (c) => StatefulBuilder(builder: (c, setD) {
      Future<void> save() async {
        if (busy) return;
        setD(() {
          busy = true;
          error = null;
        });
        final err = await lb.setName(ctrl.text);
        if (!c.mounted) return;
        if (err == null) {
          Navigator.pop(c, true);
        } else {
          setD(() {
            busy = false;
            error = err;
          });
        }
      }

      return AlertDialog(
        title: Text(firstStart ? 'Wie heißt du im Spiel?' : 'Spitzname ändern'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
                'Dein Name erscheint in der gemeinsamen Rangliste, die alle sehen, die das Spiel spielen.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 16,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => save(),
              decoration: InputDecoration(
                labelText: 'Spitzname',
                hintText: 'z. B. TurboByte',
                errorText: error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tipp: Nimm einen Fantasienamen. Kein echter Name, keine Klasse, keine Schule, kein Betrieb. '
              'Gespeichert werden nur Spitzname und Punkte, keine E-Mail.',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(c, false),
            child: Text(firstStart ? 'Später' : 'Abbrechen'),
          ),
          FilledButton(
            onPressed: busy ? null : save,
            child: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Speichern'),
          ),
        ],
      );
    }),
  );
  // ctrl nicht sofort freigeben: der Dialog nutzt ihn noch während er ausblendet.
  return ok ?? false;
}

/// Live-Rangliste: lädt alle 10 Sekunden neu, solange sie offen ist.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final _lb = Leaderboard.instance;
  LbBoard? _board;
  String? _error;
  DateTime? _updated;
  Timer? _timer;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
    // Anzeige „vor x s aktualisiert“ weiterzählen
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await _lb.fetch();
      if (!mounted) return;
      setState(() {
        _board = b;
        _error = null;
        _updated = DateTime.now();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Keine Verbindung zur Rangliste. Neuer Versuch in ein paar Sekunden …');
    }
  }

  Future<void> _rename() async {
    if (await askPlayerName(context)) _load();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    final ago = _updated == null ? null : DateTime.now().difference(_updated!).inSeconds;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rangliste'),
        backgroundColor: const Color(0xFF141826),
        actions: [
          IconButton(tooltip: 'Jetzt aktualisieren', onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              child: Row(children: [
                const Icon(Icons.person, color: kAccent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _lb.hasName ? 'Du spielst als „${_lb.name}“' : 'Du hast noch keinen Namen und erscheinst nicht in der Rangliste.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: _rename,
                  icon: const Icon(Icons.edit, size: 18),
                  label: Text(_lb.hasName ? 'Ändern' : 'Name wählen'),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _error == null && b != null ? kGood : kBad,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _error != null
                    ? 'Offline'
                    : (b == null ? 'Lädt …' : 'Live · ${b.total} Spieler · aktualisiert vor ${ago ?? 0} s'),
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ]),
            const SizedBox(height: 4),
            const Text(
              'Es zählt dein bester Lauf in AP1, AP2, Gemischt oder Rechnen (ohne Themenauswahl).',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: kBad)),
            ],
            const SizedBox(height: 12),
            if (b != null && b.top.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Noch niemand eingetragen. Spiel einen Lauf und sei die Nummer 1!',
                    textAlign: TextAlign.center),
              ),
            if (b != null)
              for (final e in b.top) _row(e),
            if (b != null && b.me == null && _lb.lastMe != null && _lb.lastMe!.rank > 100) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Center(child: Text('…', style: TextStyle(color: Colors.white38))),
              ),
              _row(_lb.lastMe!),
            ],
            const SizedBox(height: 16),
            const Text(
              'Fair Play: Jeder Lauf braucht ein Ticket vom Server, und die Punkte müssen zur echten Laufzeit passen. '
              'Gefälschte Ergebnisse werden abgelehnt.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(LbEntry e) {
    final medal = switch (e.rank) {
      1 => kGold,
      2 => const Color(0xFFCFD8DC),
      3 => const Color(0xFFFFAB91),
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: e.me ? kAccent.withValues(alpha: 0.18) : const Color(0xFF1A1F33),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: e.me ? kAccent : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        SizedBox(
          width: 44,
          child: Text('#${e.rank}',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: medal ?? Colors.white70)),
        ),
        Expanded(
          child: Text(e.me ? '${e.name} (du)' : e.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        Text(Leaderboard.modeLabels[e.mode] ?? e.mode,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(width: 14),
        Text('${e.score}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: kAccent)),
      ]),
    );
  }
}
