import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';

/// Ein Eintrag in der gemeinsamen Rangliste.
class LbEntry {
  LbEntry(this.rank, this.name, this.score, this.mode, this.me);

  factory LbEntry.fromJson(Map<String, dynamic> j) => LbEntry(
        (j['rank'] as num).toInt(),
        j['name'] as String,
        (j['score'] as num).toInt(),
        (j['mode'] as String?) ?? 'mix',
        j['me'] == true,
      );

  final int rank;
  final String name;
  final int score;
  final String mode;
  final bool me;
}

class LbBoard {
  LbBoard(this.total, this.top, this.me);
  final int total;
  final List<LbEntry> top;
  final LbEntry? me;
}

/// Gemeinsame Rangliste über die Netlify-Seite des Spiels
/// (netlify/functions/leaderboard.mts). Funktioniert im Browser und in den
/// installierten Versionen, weil alle dieselbe Adresse ansprechen.
///
/// Gespeichert wird nur ein selbst gewählter Spitzname und eine zufällige
/// Spieler-ID – keine E-Mail, kein echter Name.
class Leaderboard {
  Leaderboard._();
  static final Leaderboard instance = Leaderboard._();

  /// Modi, die in die Rangliste zählen (ohne Themenfilter, damit es fair bleibt).
  static const rankedModes = {'ap1', 'ap2', 'mix', 'rechnen'};

  static const modeLabels = {
    'ap1': 'AP1',
    'ap2': 'AP2',
    'mix': 'Gemischt',
    'rechnen': 'Rechnen',
  };

  SharedPreferences? _prefs;

  /// Text für den Ergebnis-Bildschirm, z. B. „Platz 3 von 25“.
  final ValueNotifier<String?> lastResult = ValueNotifier(null);

  /// Ändert sich, wenn der Name gesetzt wurde.
  final ValueNotifier<int> changed = ValueNotifier(0);

  Uri _u([String query = '']) => Uri.parse('${Account.base}/api/leaderboard$query');

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (playerId.isEmpty) return; // Getter legt die ID beim ersten Start an
  }

  /// Zufällige Spieler-ID. Wird neu angelegt, falls sie fehlt
  /// (z. B. nach dem Laden eines alten Cloud-Spielstands).
  String get playerId {
    final p = _prefs;
    if (p == null) return '';
    var id = p.getString('lb_id');
    if (id == null || id.length < 16) {
      final r = Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      p.setString('lb_id', id);
    }
    return id;
  }

  /// Spitzname oder null, wenn noch keiner gewählt wurde.
  String? get name => _prefs?.getString('lb_name');

  bool get hasName => (name ?? '').isNotEmpty;

  /// Gleiche Regeln wie auf dem Server. Gibt eine Fehlermeldung oder null zurück.
  static String? validate(String raw) {
    final n = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (n.length < 2) return 'Mindestens 2 Zeichen';
    if (n.length > 16) return 'Höchstens 16 Zeichen';
    if (!RegExp(r'^[\p{L}\p{N} _.\-]+$', unicode: true).hasMatch(n)) {
      return 'Nur Buchstaben, Zahlen, Leerzeichen und _ . -';
    }
    if (n.contains('@')) return 'Bitte keine E-Mail-Adresse';
    return null;
  }

  /// Speichert den Namen lokal und meldet ihn an den Server.
  /// Gibt eine Fehlermeldung zurück, wenn der Server den Namen ablehnt.
  Future<String?> setName(String raw) async {
    final n = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final err = validate(n);
    if (err != null) return err;
    try {
      final r = await http
          .post(_u(),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({'id': playerId, 'name': n, 'score': 0, 'mode': 'mix'}))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 422) return 'Dieser Name ist nicht erlaubt';
    } catch (_) {
      // Offline: Name trotzdem lokal speichern, er wird beim nächsten Lauf übertragen.
    }
    await _prefs?.setString('lb_name', n);
    changed.value++;
    return null;
  }

  /// Punktestand nach einem Lauf eintragen (der Server behält den besten).
  Future<void> submit(int score, String mode) async {
    lastResult.value = null;
    if (!hasName || score <= 0 || !rankedModes.contains(mode)) return;
    lastResult.value = 'Rangliste: wird eingetragen …';
    try {
      final r = await http
          .post(_u(),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({'id': playerId, 'name': name, 'score': score, 'mode': mode}))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) {
        lastResult.value = 'Rangliste: nicht eingetragen (${r.statusCode})';
        return;
      }
      final b = _parse(r.body);
      final me = b.me;
      lastResult.value = me == null
          ? 'Rangliste: nicht eingetragen'
          : 'Rangliste: Platz ${me.rank} von ${b.total} · Bestwert ${me.score}';
    } catch (_) {
      lastResult.value = 'Rangliste: offline, nicht eingetragen';
    }
  }

  Future<LbBoard> fetch() async {
    final r = await http.get(_u('?id=$playerId')).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return _parse(r.body);
  }

  LbBoard _parse(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final top = (j['top'] as List<dynamic>)
        .map((e) => LbEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final me = j['me'] is Map<String, dynamic> ? LbEntry.fromJson(j['me'] as Map<String, dynamic>) : null;
    return LbBoard((j['total'] as num).toInt(), top, me);
  }
}
