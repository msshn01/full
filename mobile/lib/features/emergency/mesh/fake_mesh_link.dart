import 'dart:async';

import 'package:flutter/foundation.dart';

import 'identity.dart';
import 'mesh_link.dart';
import 'mesh_protocol.dart';

/// Kart olmadan arayüzü denemek ve sunumda kart arızalanırsa demo göstermek için sahte kart.
/// Komutlara protocol.h'deki örnek cevapları üretir (ör. SEND → SENT, 1 sn sonra ACK).
class FakeMeshLink implements MeshLink {
  FakeMeshLink({this.delayScale = 1.0, this.simulateRescue = true});

  /// Testlerde gecikmeleri kısaltmak için (0 = hemen).
  final double delayScale;

  /// SOS'tan bir süre sonra "Ekip yolda" gelsin mi (demo için).
  final bool simulateRescue;

  static const cards = <CardAd>[
    CardAd(
      id: 'F0DE00000001',
      name: 'ACIL-DEMO-BINA',
      role: CardRole.bina,
      acil: false,
      rssi: -48,
    ),
    CardAd(
      id: 'F0DE00000002',
      name: 'TOPLANMA-DEMO',
      role: CardRole.toplanma,
      acil: false,
      rssi: -63,
    ),
    CardAd(
      id: 'F0DE00000003',
      name: 'KURTARMA-DEMO',
      role: CardRole.kurtarici,
      acil: false,
      rssi: -77,
    ),
  ];
  static const _locations = {
    'F0DE00000001': '39.74700,39.49100',
    'F0DE00000002': '39.74600,39.49000',
    'F0DE00000003': '39.75000,39.49500',
  };

  /// Demo kişisi: mesaj atılınca cevap verir.
  static const demoContact = 'DE0000A1';

  final _lines = StreamController<String>.broadcast();
  final _connected = ValueNotifier<bool>(false);
  final _timers = <Timer>[];

  CardAd? _card;
  bool _acil = false;
  bool _rescuerConn = false;
  bool _admin = false;
  int _pinFails = 0;
  String? _person;
  String? _myDigest;
  int _sosVersion = 0;
  int _msgCounter = 0x1A00;
  int _tokens = 5;

  /// Karttaki örnek kayıtlar (kurtarıcı ekranı için).
  final Map<String, String> _records = {
    '2A2A2A2A': 'REC 2A2A2A2A YARDIM 2 482915 F0DE00000001 39.74700,39.49100 39.74713,39.49048 15 0003 2 3 4 1 0 Ayse|sol daire, kapi sikisti',
    '3B3B3B3B': 'REC 3B3B3B3B OLASI_MAHSUR 1 - F0DE00000001 39.74700,39.49100 - 0 0001 1 - 12 2 1 -|',
    '4C4C4C4C': 'REC 4C4C4C4C GUVENDE 3 - F0DE00000002 39.74600,39.49000 - 0 0010 3 0 20 1 0 Mehmet|',
  };

  @override
  Stream<String> get lines => _lines.stream;

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  bool get isFake => true;

  String get _loc => _locations[_card?.id] ?? '-';
  String get _role => _card?.role?.code ?? 'BINA';
  String get _mod => _acil ? 'ACIL' : 'NORMAL';

  void _emit(String line, [int ms = 0]) {
    final d = Duration(milliseconds: (ms * delayScale).round());
    if (d == Duration.zero) {
      scheduleMicrotask(() {
        if (!_lines.isClosed && _connected.value) _lines.add(line);
      });
      return;
    }
    _timers.removeWhere((t) => !t.isActive); // liste sınırsız büyümesin
    _timers.add(
      Timer(d, () {
        if (!_lines.isClosed && _connected.value) _lines.add(line);
      }),
    );
  }

  String _info() =>
      'INFO ${_card!.id} ${_card!.name} $_role $_mod $_loc 39.75200,39.49000 1 ${_records.length} 0.4';

  @override
  Future<MeshPermission> ensureReady() async => MeshPermission.granted;

  @override
  Future<List<CardAd>> scan({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    await Future<void>.delayed(
      Duration(milliseconds: (600 * delayScale).round()),
    );
    return [
      for (final c in cards)
        CardAd(id: c.id, name: c.name, role: c.role, acil: _acil, rssi: c.rssi),
    ];
  }

  @override
  Future<void> connect(CardAd card) async {
    await Future<void>.delayed(
      Duration(milliseconds: (400 * delayScale).round()),
    );
    _card = card;
    _person = null; // her bağlantıda yeniden HELLO gerekir
    _rescuerConn = false;
    _admin = false;
    _connected.value = true;
    _emit(_info());
  }

  @override
  Future<void> disconnect() async {
    _connected.value = false;
    _rescuerConn = false;
    _admin = false;
  }

  /// Testler için: bağlantıyı beklenmedik şekilde kopar.
  void simulateDrop() => _connected.value = false;

  @override
  Future<void> sendLine(String line) async {
    if (!_connected.value) throw StateError('Karta bağlı değil');
    final sp = line.indexOf(' ');
    final cmd = sp < 0 ? line : line.substring(0, sp);
    final args = sp < 0 ? <String>[] : line.substring(sp + 1).split(' ');
    switch (cmd) {
      case 'HELLO':
        _person = args.isNotEmpty ? args[0] : null;
        _emit('ID ${_card!.id} $_loc $_person $_role $_mod', 80);
        if (_card!.role == CardRole.toplanma &&
            _acil &&
            !_rescuerConn &&
            _person != null) {
          _emit('DURUM_DEGISTI $_person GUVENDE 4', 500);
        }
      case 'BILGI':
        _emit(_info(), 80);
      case 'SEND':
        // Gerçek kart gibi: HELLO olmadan mesaj kabul edilmez.
        if (_person == null) return _emit('ERR once HELLO', 50);
        if (args.length < 4) {
          return _emit('ERR SEND <KISI> <KART> <KONUM> <HAZIR> [metin]');
        }
        final to = args[0];
        final quick = int.tryParse(args[3]) ?? 0;
        final text = args.length > 4 ? args.sublist(4).join(' ') : '';
        if (text.isEmpty && quick == 0) return _emit('ERR bos mesaj', 50);
        if (_acil && text.isNotEmpty) {
          if (_tokens == 0) {
            return _emit('ERR mesaj hakkin doldu, 240 sn sonra yeni hak', 50);
          }
          _tokens--;
          _emit('JETON $_tokens 300', 100);
        }
        final id = (++_msgCounter).toRadixString(16).toUpperCase();
        _emit('SENT $id $to', 300);
        if (to == demoContact) {
          _emit('ACK $id $to F0DE00000002 39.74600,39.49000 2 Zeynep', 1000);
          _emit(
            'MSG ${(++_msgCounter).toRadixString(16).toUpperCase()} $to F0DE00000002 '
            '39.74600,39.49000 2 2 Zeynep|Toplanma alanindayim, sen iyi misin?',
            2500,
          );
        } else {
          _emit('STORED $id $to F0DE00000001 39.74700,39.49100 1', 1200);
        }
      case 'JETON':
        _emit(_acil ? 'JETON $_tokens 300' : 'JETON 5 0', 50);
      case 'SOS':
        if (_person == null) return _emit('ERR once HELLO', 50);
        _sosVersion++;
        _myDigest = args.length > 2 && args[2] != '-' ? args[2] : _myDigest;
        _emit(
          'SOS_OK ${(++_msgCounter).toRadixString(16).toUpperCase()} $_sosVersion',
          300,
        );
        if (!_acil) {
          _acil = true;
          _emit('MOD ACIL', 600);
        }
        _emit('MERKEZ_ALDI $_person', 2500);
        if (simulateRescue && _sosVersion == 1) {
          _emit('DURUM_DEGISTI $_person EKIP_YOLDA 2', 9000);
        }
      case 'GUVENDE':
        if (_person == null) return _emit('ERR once HELLO', 50);
        if (_myDigest != null) {
          final secret = args.isNotEmpty ? args[0] : '';
          if (secret.length != 16 ||
              closeDigest(hexToBytes(secret)) != _myDigest) {
            return _emit('ERR kapatma sirri yanlis veya eksik', 80);
          }
        }
        _myDigest = null;
        _sosVersion = 0;
        _emit('OK GUVENDE', 100);
        _emit('DURUM_DEGISTI $_person GUVENDE 1', 300);
      case 'KURTARICI':
        _rescuerConn = true;
        _emit('OK KURTARICI', 50);
      case 'LISTE':
        var n = 0;
        for (final r in _records.values) {
          _emit(r, 60 + 40 * n++);
        }
        _emit('LISTE_SON $n', 60 + 40 * n);
      case 'ALDIM':
        final p = args.isNotEmpty ? args[0] : '';
        final rec = _records[p];
        if (rec == null) return _emit('ERR bu kartta boyle bir kayit yok', 50);
        if (rec.contains(' GUVENDE ')) {
          return _emit('ERR kisi zaten guvende', 50);
        }
        _records[p] = rec.replaceFirstMapped(
          RegExp(r'^REC (\S+) (\S+) (\d+)'),
          (m) => 'REC ${m[1]} EKIP_YOLDA ${int.parse(m[3]!) + 1}',
        );
        _emit('OK ALDIM', 80);
        if (_rescuerConn) _emit(_records[p]!, 200);
      case 'YAKIN':
        _emit('GORULEN 5D5D5D5D CEVAPSIZ -71 -64 35 1 22 20 0', 80);
        _emit('YAKIN_SON 1', 140);
      case 'ARA':
        final code = args.isNotEmpty ? args[0] : '';
        if (code == '482915') {
          _emit('SONUC $code YARDIM_BEKLIYOR 4', 200);
        } else {
          _emit('SONUC $code HABER_YOK -', 200);
        }
      case 'YETKILI':
        if (args.isNotEmpty && args[0] == '2026') {
          _admin = true;
          _pinFails = 0;
          _emit('OK YETKILI', 80);
        } else if (++_pinFails >= 5) {
          _pinFails = 0;
          _emit('ERR PIN yanlis, kart 300 sn kilitlendi', 80);
        } else {
          _emit('ERR PIN yanlis (${5 - _pinFails} deneme kaldi)', 80);
        }
      case 'MOD' || 'KAPAT' || 'GORULDU' || 'KUR':
        if (!_admin) {
          return _emit('ERR yetkili girisi gerekli (YETKILI <PIN>)', 50);
        }
        if (cmd == 'MOD') {
          _acil = args.isNotEmpty && args[0] == 'ACIL';
          _emit('OK MOD', 80);
          _emit('MOD $_mod', 200);
        } else if (cmd == 'KAPAT') {
          final p = args.isNotEmpty ? args[0] : '';
          final rec = _records[p];
          if (rec != null) {
            _records[p] = rec.replaceFirstMapped(
              RegExp(r'^REC (\S+) (\S+) (\d+)'),
              (m) => 'REC ${m[1]} GUVENDE ${int.parse(m[3]!) + 1}',
            );
          }
          _emit('OK KAPAT', 80);
        } else if (cmd == 'GORULDU') {
          _emit('OK GORULDU', 80);
        } else {
          _emit('OK KUR ${args.isNotEmpty ? args[0] : ''}', 80);
          _emit(_info(), 160);
        }
      default:
        _emit('ERR bilinmeyen komut', 50);
    }
  }

  @override
  Future<void> openSettings() async {}

  /// Bekleyen sahte cevapları iptal eder (testler bitmeden zamanlayıcı kalmasın).
  void cancelPending() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    cancelPending();
    _connected.value = false;
    _lines.close();
  }
}
