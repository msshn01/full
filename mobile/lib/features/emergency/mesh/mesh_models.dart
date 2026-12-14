import 'mesh_codec.dart';
import 'mesh_protocol.dart';

/// Bağlı kartın bilgisi (INFO satırından).
class CardInfo {
  const CardInfo({
    required this.id,
    required this.name,
    required this.role,
    required this.acil,
    required this.location,
    required this.phones,
    required this.records,
    required this.airPercent,
  });

  factory CardInfo.fromLine(InfoLine l) => CardInfo(
    id: l.card,
    name: l.name,
    role: l.role,
    acil: l.acil,
    location: l.location,
    phones: l.phones,
    records: l.records,
    airPercent: l.airPercent,
  );

  final String id;
  final String name;
  final CardRole? role;
  final bool acil;
  final String location;
  final int phones;
  final int records;
  final double airPercent;

  /// Kanal doluluğu %10'a yaklaşınca ağ yoğun sayılır.
  bool get busy => airPercent >= 8;
}

class MeshContact {
  MeshContact({
    required this.person,
    required this.name,
    this.hintCard,
    this.hintLocation,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  final String person;
  String name;
  String? hintCard;
  String? hintLocation;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
    'p': person,
    'n': name,
    'c': hintCard,
    'l': hintLocation,
    't': updatedAt.millisecondsSinceEpoch,
  };

  factory MeshContact.fromJson(Map<String, dynamic> j) => MeshContact(
    person: j['p'] as String,
    name: j['n'] as String? ?? '-',
    hintCard: j['c'] as String?,
    hintLocation: j['l'] as String?,
    updatedAt: DateTime.fromMillisecondsSinceEpoch(j['t'] as int? ?? 0),
  );
}

/// Mesajın durumu (tik işaretleri).
enum MsgState {
  pending, // karta yazıldı, SENT bekleniyor
  sent, // ✓ karta ulaştı, ağa çıktı
  stored, // ✓✓ gri: alıcının kartında bekliyor
  delivered, // ✓✓ mavi: alıcının telefonuna ulaştı
  timeout, // ulaşılamadı
  failed, // karta yazılamadı / kart reddetti
}

class ChatMessage {
  ChatMessage({
    required this.person,
    required this.mine,
    required this.text,
    this.quick = 0,
    this.state = MsgState.delivered,
    this.msgId,
    this.hops,
    DateTime? at,
  }) : at = at ?? DateTime.now();

  final String person;
  final bool mine;
  final String text;
  final int quick;
  MsgState state;
  String? msgId;
  int? hops;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'p': person,
    'm': mine,
    'x': text,
    'q': quick,
    's': state.name,
    'i': msgId,
    'h': hops,
    't': at.millisecondsSinceEpoch,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    var state = MsgState.values.firstWhere(
      (s) => s.name == j['s'],
      orElse: () => MsgState.delivered,
    );
    // Uygulama kapanırken SENT beklenen mesaj: karta ulaşıp ulaşmadığı bilinmiyor.
    if (state == MsgState.pending) state = MsgState.failed;
    return ChatMessage(
      person: j['p'] as String,
      mine: j['m'] as bool? ?? false,
      text: j['x'] as String? ?? '',
      quick: j['q'] as int? ?? 0,
      state: state,
      msgId: j['i'] as String?,
      hops: j['h'] as int?,
      at: DateTime.fromMillisecondsSinceEpoch(j['t'] as int? ?? 0),
    );
  }
}

/// Kullanıcının kendi SOS'u. Bağlantı kopsa da telefonda saklanır.
class MySos {
  MySos({
    required this.secretHex,
    required this.needs,
    required this.people,
    this.floor,
    this.note = '',
    this.status = MeshStatus.yardim,
    this.changedBy = 1,
    this.delivered = false,
    this.merkezAldi = false,
    this.version = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Kapatma sırrı (16 hex). "Kurtarıldım" derken gider.
  final String secretHex;
  int needs;
  int people;
  int? floor;
  String note;
  MeshStatus status;
  int changedBy;

  /// SOS_OK alındı: karta ulaştı.
  bool delivered;
  bool merkezAldi;
  int version;
  final DateTime createdAt;

  bool get closed => status == MeshStatus.guvende;

  Map<String, dynamic> toJson() => {
    's': secretHex,
    'n': needs,
    'p': people,
    'f': floor,
    'x': note,
    'st': status.code,
    'by': changedBy,
    'd': delivered,
    'm': merkezAldi,
    'v': version,
    't': createdAt.millisecondsSinceEpoch,
  };

  factory MySos.fromJson(Map<String, dynamic> j) => MySos(
    secretHex: j['s'] as String,
    needs: j['n'] as int? ?? 0,
    people: j['p'] as int? ?? 1,
    floor: j['f'] as int?,
    note: j['x'] as String? ?? '',
    status: MeshStatus.fromCode(j['st'] as String? ?? 'YARDIM'),
    changedBy: j['by'] as int? ?? 1,
    delivered: j['d'] as bool? ?? false,
    merkezAldi: j['m'] as bool? ?? false,
    version: j['v'] as int? ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(j['t'] as int? ?? 0),
  );
}
