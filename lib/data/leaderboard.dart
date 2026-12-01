import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';

/// Ein Eintrag in der gemeinsamen Rangliste.
class LbEntry {
  LbEntry(this.rank, this.name, this.score, this.mode, this.tag, this.me);

  factory LbEntry.fromJson(Map<String, dynamic> j, String myTag) => LbEntry(
        (j['rank'] as num).toInt(),
        j['name'] as String,
        (j['score'] as num).toInt(),
        (j['mode'] as String?) ?? 'mix',
        (j['tag'] as String?) ?? '',
        j['tag'] == myTag,
      );

  final int rank;
  final String name;
  final int score;
  final String mode;

  /// Öffentliches Kürzel (Hash der geheimen Spieler-ID).
  final String tag;
  final bool me;
}

class LbBoard {
  LbBoard(this.total, this.top, this.me);
  final int total;
  final List<LbEntry> top;
  final LbEntry? me;
}

/// Laufdaten, die der Server auf Plausibilität prüft.
class LbRunData {
  const LbRunData({required this.distance, required this.correct, required this.wrong, required this.coins});
  final int distance;
  final int correct;
  final int wrong;
  final int coins;

  Map<String, int> toJson() =>
      {'distance': distance, 'correct': correct, 'wrong': wrong, 'coins': coins};
}

/// Gemeinsame Rangliste über die Netlify-Seite des Spiels
/// (netlify/functions/rangliste-*.mts, Sicherheitskonzept in SECURITY.md).
///
/// Ablauf: Beim Start eines Laufs holt das Spiel ein Einmal-Ticket. Am Ende
/// schickt es Punkte und Laufdaten mit diesem Ticket. Der Server prüft, ob
/// die Werte zur echten Laufzeit passen.
///
/// Gespeichert wird nur ein selbst gewählter Spitzname und eine zufällige
/// Spieler-ID (bleibt geheim, öffentlich ist nur ein Hash-Kürzel).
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

  /// Eigener Eintrag aus der letzten Eintragung (auch außerhalb der Top 100).
  LbEntry? lastMe;

  String? _ticket;
  String? _ticketMode;
  Future<void>? _ticketRequest;

  Uri _u(String path) => Uri.parse('${Account.base}/api/leaderboard$path');

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (playerId.isEmpty) return; // Getter legt die ID beim ersten Start an
  }

  /// Geheime, zufällige Spieler-ID (128 Bit). Wird neu angelegt, falls sie fehlt
  /// (z. B. nach dem Laden eines alten Cloud-Spielstands).
  String get playerId {
    final p = _prefs;
    if (p == null) return '';
    var id = p.getString('lb_id');
    if (id == null || !RegExp(r'^[a-f0-9]{32,64}$').hasMatch(id)) {
      final r = Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      p.setString('lb_id', id);
    }
    return id;
  }

  /// Öffentliches Kürzel einer ID (so erkennt die App sich in der Liste).
  static String tagOf(String id) => sha256.convert(utf8.encode(id)).toString().substring(0, 12);

  String get myTag => tagOf(playerId);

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
    return null;
  }

  static String _error(http.Response r, String fallback) {
    try {
      final e = (jsonDecode(r.body) as Map<String, dynamic>)['error'];
      if (e is String && e.isNotEmpty) return e;
    } catch (_) {}
    return fallback;
  }

  /// Speichert den Namen lokal und meldet ihn an den Server.
  /// Gibt eine Fehlermeldung zurück, wenn der Server den Namen ablehnt.
  Future<String?> setName(String raw) async {
    final n = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final err = validate(n);
    if (err != null) return err;
    try {
      final r = await http
          .post(_u('/submit'),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({'id': playerId, 'name': n, 'rename': true}))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 409) return 'Dieser Name ist schon vergeben';
      if (r.statusCode == 422) return 'Dieser Name ist nicht erlaubt';
      if (r.statusCode == 403) return _error(r, 'Nicht erlaubt');
    } catch (_) {
      // Offline: Name trotzdem lokal speichern, er wird beim nächsten Lauf geprüft.
    }
    await _prefs?.setString('lb_name', n);
    changed.value++;
    return null;
  }

  /// Zu Beginn eines Laufs: Einmal-Ticket holen (läuft im Hintergrund).
  void startRun(String mode) {
    _ticket = null;
    _ticketMode = null;
    if (!hasName || !rankedModes.contains(mode)) {
      _ticketRequest = null;
      return;
    }
    _ticketRequest = _requestTicket(mode);
  }

  Future<void> _requestTicket(String mode) async {
    try {
      final r = await http
          .post(_u('/start'),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({'id': playerId, 'mode': mode}))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        final t = (jsonDecode(r.body) as Map<String, dynamic>)['ticket'];
        if (t is String) {
          _ticket = t;
          _ticketMode = mode;
        }
      }
    } catch (_) {
      // offline: dieser Lauf zählt nicht für die Rangliste
    }
  }

  /// Punktestand nach einem Lauf eintragen (der Server behält den besten).
  Future<void> submit(int score, String mode, LbRunData run) async {
    lastResult.value = null;
    if (!hasName || score <= 0 || !rankedModes.contains(mode)) return;
    lastResult.value = 'Rangliste: wird eingetragen …';
    await _ticketRequest;
    final ticket = _ticket;
    final ticketMode = _ticketMode;
    _ticket = null; // Ticket gilt nur einmal
    if (ticket == null || ticketMode != mode) {
      lastResult.value = 'Rangliste: Lauf nicht gezählt (beim Start offline)';
      return;
    }
    try {
      final r = await http
          .post(_u('/submit'),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({
                'id': playerId,
                'name': name,
                'ticket': ticket,
                'score': score,
                'mode': mode,
                'stats': run.toJson(),
              }))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) {
        lastResult.value = 'Rangliste: nicht gezählt – ${_error(r, 'Fehler ${r.statusCode}')}';
        return;
      }
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final me = j['me'] is Map<String, dynamic>
          ? LbEntry.fromJson(j['me'] as Map<String, dynamic>, myTag)
          : null;
      lastMe = me;
      lastResult.value = me == null
          ? 'Rangliste: nicht eingetragen'
          : 'Rangliste: Platz ${me.rank} von ${(j['total'] as num).toInt()} · Bestwert ${me.score}';
    } catch (_) {
      lastResult.value = 'Rangliste: offline, nicht eingetragen';
    }
  }

  Future<LbBoard> fetch() async {
    final r = await http.get(_u('')).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return parse(r.body, myTag);
  }

  static LbBoard parse(String body, String myTag) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final top = (j['top'] as List<dynamic>)
        .map((e) => LbEntry.fromJson(e as Map<String, dynamic>, myTag))
        .toList();
    final me = top.where((e) => e.me).firstOrNull;
    return LbBoard((j['total'] as num).toInt(), top, me);
  }
}
