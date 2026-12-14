import 'identity.dart';
import 'mesh_protocol.dart';

/// Karttan gelen bir satır. Türü ilk kelimeden anlaşılır (protocol.h §12 "KART → TELEFON").
/// Bilinmeyen ya da bozuk satır [UnknownLine] olur: uygulama çökmez, yok sayar.
sealed class MeshEvent {
  const MeshEvent();
}

class InfoLine extends MeshEvent {
  const InfoLine({
    required this.card,
    required this.name,
    required this.role,
    required this.acil,
    required this.location,
    required this.phones,
    required this.records,
    required this.airPercent,
  });
  final String card;
  final String name;
  final CardRole? role;
  final bool acil;
  final String location;
  final int phones;
  final int records;
  final double airPercent;
}

class IdLine extends MeshEvent {
  const IdLine({
    required this.card,
    required this.location,
    required this.person,
    required this.role,
    required this.acil,
  });
  final String card;
  final String location;
  final String person;
  final CardRole? role;
  final bool acil;
}

class SentLine extends MeshEvent {
  const SentLine(this.msgId, this.person);
  final String msgId;
  final String person;
}

class StoredLine extends MeshEvent {
  const StoredLine(
    this.msgId,
    this.person,
    this.card,
    this.location,
    this.hops,
  );
  final String msgId;
  final String person;
  final String card;
  final String location;
  final int hops;
}

class AckLine extends MeshEvent {
  const AckLine(
    this.msgId,
    this.person,
    this.card,
    this.location,
    this.hops,
    this.name,
  );
  final String msgId;
  final String person;
  final String card;
  final String location;
  final int hops;
  final String name;
}

class TimeoutLine extends MeshEvent {
  const TimeoutLine(this.msgId, this.person);
  final String msgId;
  final String person;
}

class MsgLine extends MeshEvent {
  const MsgLine({
    required this.msgId,
    required this.from,
    required this.card,
    required this.location,
    required this.hops,
    required this.quick,
    required this.name,
    required this.text,
  });
  final String msgId;
  final String from;
  final String card;
  final String location;
  final int hops;
  final int quick;
  final String name;
  final String text;
}

class JetonLine extends MeshEvent {
  const JetonLine(this.left, this.nextSeconds);
  final int left;
  final int nextSeconds;
}

class SosOkLine extends MeshEvent {
  const SosOkLine(this.msgId, this.version);
  final String msgId;
  final int version;
}

class MerkezAldiLine extends MeshEvent {
  const MerkezAldiLine(this.person);
  final String person;
}

class DurumLine extends MeshEvent {
  const DurumLine(this.person, this.status, this.by);
  final String person;
  final MeshStatus status;
  final int by;
}

/// Karttaki bir yardım kaydı (LISTE cevabı / kurtarıcı bildirimi).
class RecLine extends MeshEvent {
  const RecLine({
    required this.person,
    required this.status,
    required this.version,
    required this.tcCode,
    required this.buildingCard,
    required this.buildingLocation,
    required this.gps,
    required this.accuracyM,
    required this.needs,
    required this.people,
    required this.floor,
    required this.minutesAgo,
    required this.hops,
    required this.automatic,
    required this.name,
    required this.note,
  });
  final String person;
  final MeshStatus status;
  final int version;
  final String? tcCode;
  final String buildingCard;
  final String buildingLocation;
  final String gps;
  final int accuracyM;
  final int needs;
  final int people;
  final int? floor;
  final int minutesAgo;
  final int hops;
  final bool automatic;
  final String name;
  final String note;
}

class ListEndLine extends MeshEvent {
  const ListEndLine(this.count);
  final int count;
}

class SeenLine extends MeshEvent {
  const SeenLine({
    required this.person,
    required this.status,
    required this.rssiAvg,
    required this.rssiBest,
    required this.firstMin,
    required this.lastMin,
    required this.count,
    required this.battery,
    required this.moving,
  });
  final String person;
  final MeshStatus status;
  final int rssiAvg;
  final int rssiBest;
  final int firstMin;
  final int lastMin;
  final int count;
  final int battery;
  final bool moving;
}

class NearEndLine extends MeshEvent {
  const NearEndLine(this.count);
  final int count;
}

enum SearchResult {
  iyi,
  yardimBekliyor,
  ekipYolda,
  haberYok;

  static SearchResult fromCode(String s) => switch (s) {
    'IYI' => iyi,
    'YARDIM_BEKLIYOR' => yardimBekliyor,
    'EKIP_YOLDA' => ekipYolda,
    _ => haberYok,
  };
}

class SonucLine extends MeshEvent {
  const SonucLine(this.tcCode, this.result, this.minutesAgo);
  final String tcCode;
  final SearchResult result;
  final int? minutesAgo;
}

class ModLine extends MeshEvent {
  const ModLine(this.acil);
  final bool acil;
}

class OkLine extends MeshEvent {
  const OkLine(this.what);
  final String what;
}

class ErrLine extends MeshEvent {
  const ErrLine(this.message);
  final String message;
}

class UnknownLine extends MeshEvent {
  const UnknownLine(this.raw);
  final String raw;
}

int _int(String s, [int fallback = 0]) => int.tryParse(s) ?? fallback;

/// Gelen bir satırı ayrıştırır. Hiçbir zaman hata fırlatmaz.
MeshEvent parseMeshLine(String rawLine) {
  final line = rawLine.replaceAll('\r', '').trimRight();
  try {
    final sp = line.indexOf(' ');
    final cmd = sp < 0 ? line : line.substring(0, sp);
    final rest = sp < 0 ? '' : line.substring(sp + 1);
    final f = rest.isEmpty ? const <String>[] : rest.split(' ');

    switch (cmd) {
      case 'INFO' when f.length >= 9:
        return InfoLine(
          card: f[0],
          name: f[1],
          role: CardRole.fromCode(f[2]),
          acil: f[3] == 'ACIL',
          location: f[4],
          phones: _int(f[6]),
          records: _int(f[7]),
          airPercent: double.tryParse(f[8]) ?? 0,
        );
      case 'ID' when f.length >= 5:
        return IdLine(
          card: f[0],
          location: f[1],
          person: f[2],
          role: CardRole.fromCode(f[3]),
          acil: f[4] == 'ACIL',
        );
      case 'SENT' when f.length >= 2:
        return SentLine(f[0], f[1]);
      case 'STORED' when f.length >= 5:
        return StoredLine(f[0], f[1], f[2], f[3], _int(f[4]));
      case 'ACK' when f.length >= 5:
        return AckLine(
          f[0],
          f[1],
          f[2],
          f[3],
          _int(f[4]),
          f.length > 5 ? f[5] : '-',
        );
      case 'TIMEOUT' when f.length >= 2:
        return TimeoutLine(f[0], f[1]);
      case 'MSG' when f.length >= 7:
        // Sabit 6 alan + "<ad>|<metin>" (metin boşluk ve | içerebilir).
        final tail = _afterFields(rest, 6);
        final bar = tail.indexOf('|');
        return MsgLine(
          msgId: f[0],
          from: f[1],
          card: f[2],
          location: f[3],
          hops: _int(f[4]),
          quick: _int(f[5]),
          name: bar < 0 ? tail : tail.substring(0, bar),
          text: bar < 0 ? '' : tail.substring(bar + 1),
        );
      case 'JETON' when f.length >= 2:
        return JetonLine(_int(f[0]), _int(f[1]));
      case 'SOS_OK' when f.length >= 2:
        return SosOkLine(f[0], _int(f[1]));
      case 'MERKEZ_ALDI' when f.isNotEmpty:
        return MerkezAldiLine(f[0]);
      case 'DURUM_DEGISTI' when f.length >= 2:
        return DurumLine(
          f[0],
          MeshStatus.fromCode(f[1]),
          f.length > 2 ? _int(f[2]) : 0,
        );
      case 'REC' when f.length >= 15:
        // REC + 14 sabit alan, gerisi "<ad|->|<not>".
        final tail = _afterFields(rest, 14);
        final bar = tail.indexOf('|');
        return RecLine(
          person: f[0],
          status: MeshStatus.fromCode(f[1]),
          version: _int(f[2]),
          tcCode: f[3] == '-' ? null : f[3],
          buildingCard: f[4],
          buildingLocation: f[5],
          gps: f[6],
          accuracyM: _int(f[7]),
          needs: int.tryParse(f[8], radix: 16) ?? 0,
          people: _int(f[9]),
          floor: f[10] == '-' ? null : int.tryParse(f[10]),
          minutesAgo: _int(f[11]),
          hops: _int(f[12]),
          automatic: f[13] == '1',
          name: bar < 0 ? tail : tail.substring(0, bar),
          note: bar < 0 ? '' : tail.substring(bar + 1),
        );
      case 'LISTE_SON':
        return ListEndLine(f.isEmpty ? 0 : _int(f[0]));
      case 'GORULEN' when f.length >= 9:
        return SeenLine(
          person: f[0],
          status: MeshStatus.fromCode(f[1]),
          rssiAvg: _int(f[2]),
          rssiBest: _int(f[3]),
          firstMin: _int(f[4]),
          lastMin: _int(f[5]),
          count: _int(f[6]),
          battery: _int(f[7]),
          moving: f[8] == '1',
        );
      case 'YAKIN_SON':
        return NearEndLine(f.isEmpty ? 0 : _int(f[0]));
      case 'SONUC' when f.length >= 2:
        return SonucLine(
          f[0],
          SearchResult.fromCode(f[1]),
          f.length > 2 ? int.tryParse(f[2]) : null,
        );
      case 'MOD' when f.isNotEmpty:
        return ModLine(f[0] == 'ACIL');
      case 'OK':
        return OkLine(rest);
      case 'ERR':
        return ErrLine(rest);
    }
  } catch (_) {
    // bozuk satır: aşağıda bilinmeyen sayılır
  }
  return UnknownLine(line);
}

/// [rest] içinde ilk [n] alanı (tek boşlukla ayrılmış) atlayıp kalanını döner.
String _afterFields(String rest, int n) {
  var idx = 0;
  for (var i = 0; i < n; i++) {
    final sp = rest.indexOf(' ', idx);
    if (sp < 0) return '';
    idx = sp + 1;
  }
  return rest.substring(idx);
}

/// Telefon → kart komutları (protocol.h §12). Her biri tek satır, `\n` eklenmeden döner.
class MeshCommands {
  static String hello(
    String person,
    String name, {
    String? prevCard,
    String? prevLocation,
  }) {
    final b = StringBuffer('HELLO $person ${meshName(name)}');
    if (prevCard != null || prevLocation != null) {
      b.write(' ${prevCard ?? '-'} ${prevLocation ?? '-'}');
    }
    return b.toString();
  }

  static String send(
    String to,
    String? hintCard,
    String? hintLocation,
    int quick,
    String text,
  ) {
    final t = truncateUtf8(text.replaceAll('\n', ' ').trim(), meshTextMaxBytes);
    // Geçersiz ipucu kartın her SEND'i reddetmesine yol açar: `-` gönder, mesaj yine gider.
    final card = cleanCardHint(hintCard) ?? '-';
    final loc = cleanLocationHint(hintLocation) ?? '-';
    final base = 'SEND $to $card $loc $quick';
    return t.isEmpty ? base : '$base $t';
  }

  static String sos({
    bool automatic = false,
    String? tcCode,
    String? closeDigest,
    double? lat,
    double? lng,
    int accuracyM = 0,
    int needs = 0,
    int people = 1,
    int? floor,
    DateTime? time,
    String note = '',
  }) {
    final gps = formatGeo(lat, lng);
    final unix = time == null ? '-' : '${time.millisecondsSinceEpoch ~/ 1000}';
    final n = truncateUtf8(note.replaceAll('\n', ' ').trim(), meshTextMaxBytes);
    final base =
        'SOS ${automatic ? 'OLASI_MAHSUR' : 'YARDIM'} ${tcCode ?? '-'} '
        '${closeDigest ?? '-'} $gps ${gps == '-' ? 0 : accuracyM} '
        '${needs.toRadixString(16).padLeft(4, '0').toUpperCase()} '
        '${people.clamp(0, 255)} ${floor == null ? '-' : floor.clamp(-10, 100)} $unix';
    return n.isEmpty ? base : '$base $n';
  }

  static String safe([String? secretHex]) =>
      secretHex == null ? 'GUVENDE' : 'GUVENDE $secretHex';
  static String aldim(String person) => 'ALDIM $person';
  static const liste = 'LISTE';
  static const yakin = 'YAKIN';
  static const kurtarici = 'KURTARICI';
  static const jeton = 'JETON';
  static const bilgi = 'BILGI';
  static String ara(String tcCode) => 'ARA $tcCode';
  static String yetkili(String pin) => 'YETKILI $pin';
  static String kapat(String person) => 'KAPAT $person';
  static String goruldu(String tcCode) => 'GORULDU $tcCode';
  static String mod(bool acil) => 'MOD ${acil ? 'ACIL' : 'NORMAL'}';
  static String kurRol(CardRole role) => 'KUR ROL ${role.code}';
  static String kurAd(String name) =>
      'KUR AD ${truncateUtf8(name.trim().replaceAll(RegExp(r'\s+'), '-'), 23)}';
  static String kurKonum(double lat, double lng) =>
      'KUR KONUM ${formatGeo(lat, lng)}';
}
