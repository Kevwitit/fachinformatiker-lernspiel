import 'dart:math';

import 'question_bank.dart';

/// Rechen-Modus: erzeugt Rechenaufgaben wie in der AP1 (Subnetting,
/// Zahlensysteme, Übertragungszeit, Speicherbedarf, RAID, Kalkulation).
///
/// Jede Aufgabe wird mit Zufallswerten neu gebaut, es gibt also unendlich
/// viele Varianten. Die Falschantworten sind typische Rechenfehler
/// (z. B. Netz- und Broadcastadresse vergessen, ×8 vergessen, 1000 statt 1024).
class CalcGenerator {
  CalcGenerator([Random? rng]) : _rng = rng ?? Random();

  final Random _rng;

  static const String source = 'rechnen';

  /// Alle Aufgabentypen mit Anzeigenamen (für Statistik und Prüfungsreife).
  static const Map<String, String> types = {
    'hosts': 'Hosts pro Subnetz',
    'maske': 'Subnetzmaske',
    'netz': 'Netzadresse',
    'broadcast': 'Broadcastadresse',
    'teilen': 'Netz aufteilen',
    'bin': 'Binär → Dezimal',
    'hex': 'Dezimal → Hex',
    'zeit': 'Übertragungszeit',
    'bild': 'Speicherbedarf Bild',
    'einheit': 'KiB / MiB / GiB',
    'raid': 'RAID-Kapazität',
    'mwst': 'Netto / Brutto',
  };

  /// Statistik-Schlüssel eines Aufgabentyps.
  static String statKey(String type) => 'calc:$type';

  /// Erzeugt [n] gemischte Aufgaben (jeder Typ kommt ähnlich oft dran).
  List<Question> generate(int n) {
    final keys = types.keys.toList();
    final out = <Question>[];
    var i = 0;
    while (out.length < n) {
      if (i % keys.length == 0) keys.shuffle(_rng);
      out.add(build(keys[i % keys.length]));
      i++;
    }
    return out;
  }

  Question build(String type) => switch (type) {
        'hosts' => _hosts(),
        'maske' => _maske(),
        'netz' => _netzOderBroadcast(broadcast: false),
        'broadcast' => _netzOderBroadcast(broadcast: true),
        'teilen' => _teilen(),
        'bin' => _bin(),
        'hex' => _hex(),
        'zeit' => _zeit(),
        'bild' => _bild(),
        'einheit' => _einheit(),
        'raid' => _raid(),
        'mwst' => _mwst(),
        _ => throw ArgumentError('Unbekannter Aufgabentyp: $type'),
      };

  // ------------------------------------------------------------ Hilfen

  int _pick(List<int> l) => l[_rng.nextInt(l.length)];

  /// Baut die Frage. Falschantworten, die doppelt sind oder der richtigen
  /// Antwort entsprechen, werden durch [backup] ersetzt.
  Question _q(String type, String frage, String richtig, List<String> falsch,
      String erklaerung, List<String> backup) {
    final wrong = <String>[];
    for (final f in [...falsch, ...backup]) {
      if (f != richtig && !wrong.contains(f)) wrong.add(f);
      if (wrong.length == 3) break;
    }
    return Question(
      pruefung: 'AP1',
      thema: 'Rechnen · ${types[type]}',
      frage: frage,
      richtig: richtig,
      falsch: wrong,
      erklaerung: erklaerung,
      source: source,
      key: statKey(type),
    );
  }

  static String ip(int v) =>
      [24, 16, 8, 0].map((s) => (v >> s) & 255).join('.');

  static int maskOf(int prefix) =>
      prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;

  /// Deutsche Zahl: Tausenderpunkt, Dezimalkomma, max. [digits] Nachkommastellen.
  static String de(num v, {int digits = 2, bool trim = true}) {
    final neg = v < 0;
    var s = v.abs().toStringAsFixed(digits);
    if (trim && s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    final parts = s.split('.');
    final int0 = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < int0.length; i++) {
      if (i > 0 && (int0.length - i) % 3 == 0) buf.write('.');
      buf.write(int0[i]);
    }
    final res = parts.length > 1 ? '$buf,${parts[1]}' : buf.toString();
    return neg ? '−$res' : res;
  }

  String _privateIp(int prefix) {
    final base = switch (_rng.nextInt(3)) {
      0 => (192 << 24) | (168 << 16) | (_rng.nextInt(256) << 8),
      1 => (10 << 24) | (_rng.nextInt(256) << 16) | (_rng.nextInt(256) << 8),
      _ => (172 << 24) | ((16 + _rng.nextInt(16)) << 16) | (_rng.nextInt(256) << 8),
    };
    return ip(base | (1 + _rng.nextInt(254)));
  }

  static int parseIp(String s) =>
      s.split('.').map(int.parse).fold(0, (a, b) => (a << 8) | b);

  // ------------------------------------------------------- Subnetting

  Question _hosts() {
    final p = 20 + _rng.nextInt(11); // /20 … /30
    final total = 1 << (32 - p);
    final hosts = total - 2;
    return _q(
      'hosts',
      'Wie viele nutzbare Host-Adressen hat ein /$p-Netz?',
      de(hosts),
      [de(total), de(total - 1), de((total >> 1) - 2)],
      '2^(32−$p) = ${de(total)} Adressen, minus Netz- und Broadcastadresse = ${de(hosts)}.',
      [de(total * 2 - 2), de(hosts + 1)],
    );
  }

  Question _maske() {
    final p = 17 + _rng.nextInt(14); // /17 … /30
    String m(int x) => ip(maskOf(x.clamp(1, 32)));
    return _q(
      'maske',
      'Welche Subnetzmaske gehört zu /$p?',
      m(p),
      [m(p - 1), m(p + 1), m(p - 2)],
      '/$p = $p Einsen von links. Das ergibt ${m(p)}.',
      [m(p + 2), m(p - 3)],
    );
  }

  Question _netzOderBroadcast({required bool broadcast}) {
    final p = 24 + _rng.nextInt(6); // /24 … /29
    final addr = parseIp(_privateIp(p));
    final mask = maskOf(p);
    final net = addr & mask;
    final bc = net | (~mask & 0xFFFFFFFF);
    final block = 1 << (32 - p);
    final right = broadcast ? bc : net;
    final other = broadcast ? net : bc;
    final type = broadcast ? 'broadcast' : 'netz';
    final word = broadcast ? 'Broadcastadresse' : 'Netzadresse';
    return _q(
      type,
      '$word von ${ip(addr)}/$p?',
      ip(right),
      [
        ip(other),
        ip(broadcast ? bc - 1 : net + 1),
        ip(broadcast ? (bc + block) & 0xFFFFFFFF : (net - block) & 0xFFFFFFFF),
      ],
      'Blockgröße bei /$p: $block. Netz ${ip(net)}, Broadcast ${ip(bc)}.',
      [ip(addr & 0xFFFFFF00), ip((addr & 0xFFFFFF00) | 255)],
    );
  }

  Question _teilen() {
    final start = _pick([16, 20, 22, 24]);
    final bits = 1 + _rng.nextInt(4); // 2 … 16 Subnetze
    final n = 1 << bits;
    final p = start + bits;
    return _q(
      'teilen',
      'Ein /$start-Netz wird in $n gleich große Subnetze geteilt. Neues Präfix?',
      '/$p',
      ['/${p + 1}', '/${p - 1}', '/${start + n ~/ 2}'],
      '$n Subnetze brauchen $bits zusätzliche Bits (2^$bits = $n): /$start + $bits = /$p.',
      ['/${p + 2}', '/${start + n}'],
    );
  }

  // ---------------------------------------------------- Zahlensysteme

  Question _bin() {
    final v = 17 + _rng.nextInt(239);
    final bin = v.toRadixString(2).padLeft(8, '0');
    final reversed = int.parse(bin.split('').reversed.join(), radix: 2);
    final flip = 1 << _rng.nextInt(8);
    return _q(
      'bin',
      'Welche Dezimalzahl ist ${bin.substring(0, 4)} ${bin.substring(4)} (binär)?',
      '$v',
      ['$reversed', '${v ^ flip}', '${v + 1}'],
      'Stellenwerte 128 64 32 16 8 4 2 1 der gesetzten Bits addieren = $v.',
      ['${v - 1}', '${v ^ 128}', '${v ^ 2}'],
    );
  }

  Question _hex() {
    final v = 26 + _rng.nextInt(230);
    String h(int x) => x.toRadixString(16).toUpperCase().padLeft(2, '0');
    final hx = h(v);
    final swapped = '${hx[1]}${hx[0]}';
    return _q(
      'hex',
      'Wie lautet $v (dezimal) in Hexadezimal?',
      hx,
      [swapped, h((v + 16) & 255), h((v + 1) & 255)],
      '$v : 16 = ${v ~/ 16} Rest ${v % 16} → $hx.',
      [h((v - 16) & 255), h((v - 1) & 255)],
    );
  }

  // ---------------------------------------------------- Übertragung

  Question _zeit() {
    // Größe in MB, Rate in Mbit/s, so gewählt, dass glatte Zeiten entstehen
    const combos = [
      (100, 10), (200, 16), (250, 50), (400, 100), (500, 40), (750, 100),
      (1000, 100), (1000, 250), (1500, 300), (2000, 400), (300, 25), (600, 50),
    ];
    final (mb, rate) = combos[_rng.nextInt(combos.length)];
    final secs = mb * 8 / rate;
    String t(num s) => '${de(s, digits: 1)} s';
    return _q(
      'zeit',
      'Wie lange dauert die Übertragung von $mb MB bei $rate Mbit/s?',
      t(secs),
      [t(mb / rate), t(secs * 8), t(secs / 60 * 8)],
      '$mb MB · 8 = ${de(mb * 8)} Mbit. ${de(mb * 8)} Mbit : $rate Mbit/s = ${t(secs)}.',
      [t(secs * 2), t(secs / 2)],
    );
  }

  Question _bild() {
    const sizes = [(1920, 1080), (1280, 720), (2560, 1440), (3840, 2160), (1024, 768)];
    final (w, h) = sizes[_rng.nextInt(sizes.length)];
    final depth = _pick([8, 16, 24, 32]);
    final bytes = w * h * depth / 8;
    String mb(num b) => '${de(b / 1e6)} MB';
    return _q(
      'bild',
      'Bild $w × $h Pixel, $depth Bit Farbtiefe. Speicherbedarf (1 MB = 10⁶ Byte)?',
      mb(bytes),
      [mb(bytes * 8), mb(w * h), mb(bytes / 8)],
      '$w · $h · $depth Bit : 8 = ${de(bytes, digits: 0)} Byte ≈ ${mb(bytes)}.',
      [mb(bytes * 2), mb(w * h * depth)],
    );
  }

  Question _einheit() {
    final kinds = [
      ('MiB', 'KiB'),
      ('GiB', 'MiB'),
      ('TiB', 'GiB'),
    ];
    final (big, small) = kinds[_rng.nextInt(kinds.length)];
    final n = _pick([2, 3, 4, 5, 8, 16]);
    return _q(
      'einheit',
      'Wie viele $small sind $n $big?',
      '${de(n * 1024)} $small',
      ['${de(n * 1000)} $small', '${de(n * 1024 * 1024)} $small', '${de(n * 100)} $small'],
      'Binärpräfixe: 1 $big = 1.024 $small. $n · 1.024 = ${de(n * 1024)}.',
      ['${de(n * 1024 * 8)} $small', '${de(n * 1000 * 1000)} $small'],
    );
  }

  Question _raid() {
    final level = _pick([0, 1, 5, 6, 10]);
    final disks = switch (level) {
      1 => 2,
      10 => _pick([4, 6, 8]),
      6 => _pick([4, 5, 6]),
      5 => _pick([3, 4, 5, 6]),
      _ => _pick([2, 3, 4]),
    };
    final size = _pick([1, 2, 4, 8]);
    final usable = switch (level) {
      0 => disks * size,
      1 => size,
      5 => (disks - 1) * size,
      6 => (disks - 2) * size,
      _ => disks * size ~/ 2,
    };
    String tb(int v) => '$v TB';
    return _q(
      'raid',
      'RAID $level aus $disks Platten à $size TB. Nutzbare Kapazität?',
      tb(usable),
      [tb(disks * size), tb((disks - 1) * size), tb(disks * size ~/ 2)],
      switch (level) {
        0 => 'RAID 0 verteilt nur (Striping): alle $disks Platten nutzbar.',
        1 => 'RAID 1 spiegelt: nur eine Platte ist nutzbar.',
        5 => 'RAID 5: Parität kostet eine Platte, (n − 1) · $size TB.',
        6 => 'RAID 6: doppelte Parität kostet zwei Platten, (n − 2) · $size TB.',
        _ => 'RAID 10: Spiegelung, die Hälfte ist nutzbar.',
      },
      [
        tb((disks - 2).clamp(1, 99) * size),
        tb(size),
        tb(disks * size * 2),
        tb(size * 3),
        tb(size + 1),
      ],
    );
  }

  Question _mwst() {
    final netto = _pick([80, 120, 250, 400, 500, 640, 900, 1200, 1500, 2400]);
    final brutto = netto * 1.19;
    String eur(num v) => '${de(v, trim: false)} €';
    if (_rng.nextBool()) {
      return _q(
        'mwst',
        'Nettopreis ${eur(netto)}, 19 % USt. Bruttopreis?',
        eur(brutto),
        [eur(netto * 1.07), eur(netto * 0.81), eur(netto + 19)],
        'Brutto = Netto · 1,19 = ${eur(brutto)}.',
        [eur(netto * 1.9), eur(netto * 1.019)],
      );
    }
    return _q(
      'mwst',
      'Bruttopreis ${eur(brutto)} inkl. 19 % USt. Nettopreis?',
      eur(netto),
      [eur(brutto * 0.81), eur(brutto / 1.07), eur(brutto - 19)],
      'Netto = Brutto : 1,19 = ${eur(netto)}. Achtung: Brutto · 0,81 ist falsch!',
      [eur(brutto * 0.9), eur(brutto / 1.9)],
    );
  }
}
