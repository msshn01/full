import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/core/location/location_service.dart';
import 'package:sehir_asistan/features/emergency/mesh/fake_mesh_link.dart';
import 'package:sehir_asistan/features/emergency/mesh/identity.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_codec.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_controller.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_link.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_models.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_protocol.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kartın gerçekte gönderdiği satırlar (mesh/firmware/main/*.c içindeki printf biçimleri).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Satır ayrıştırıcı (kart yazılımıyla aynı biçim)', () {
    test('INFO ve ID', () {
      final info = parseMeshLine(
        'INFO F024F99182C0 TOPLANMA-B TOPLANMA ACIL 39.74600,39.49000 39.75200,39.49000 1 2 0.4',
      );
      expect(info, isA<InfoLine>());
      info as InfoLine;
      expect(info.name, 'TOPLANMA-B');
      expect(info.role, CardRole.toplanma);
      expect(info.acil, isTrue);
      expect(info.records, 2);
      expect(info.airPercent, closeTo(0.4, 1e-9));

      final id =
          parseMeshLine('ID F024F9B15A00 - 4AC93586 BINA NORMAL\r') as IdLine;
      expect(id.card, 'F024F9B15A00');
      expect(id.location, '-');
      expect(id.acil, isFalse);
    });

    test('MSG: metin boşluk ve | içerebilir, ad ilk |\'ye kadar', () {
      final m = parseMeshLine(
        'MSG CBB3 22222222 F024F9B15A00 - 0 0 Ali|merhaba | nasilsin',
      ) as MsgLine;
      expect(m.from, '22222222');
      expect(m.name, 'Ali');
      expect(m.text, 'merhaba | nasilsin');
      final q =
          parseMeshLine('MSG 0001 22222222 F024F9B15A00 - 2 1 Ali|') as MsgLine;
      expect(q.quick, 1);
      expect(q.text, '');
      expect(q.hops, 2);
    });

    test('REC: 14 sabit alan, not boşluk içerir, ad - olabilir', () {
      final r = parseMeshLine(
        'REC 22222222 YARDIM 1 482915 F024F9B15A00 - 39.74713,39.49048 30 0011 2 3 1 0 0 Ali|sol daire, kapi sikisti',
      ) as RecLine;
      expect(r.status, MeshStatus.yardim);
      expect(r.tcCode, '482915');
      expect(r.accuracyM, 30);
      expect(needsFromMask(r.needs).map((n) => n.bit), [0, 4]);
      expect(r.floor, 3);
      expect(r.name, 'Ali');
      expect(r.note, 'sol daire, kapi sikisti');

      final auto = parseMeshLine(
        'REC 3B3B3B3B OLASI_MAHSUR 1 - F0DE00000001 39.74700,39.49100 - 0 0001 1 - 12 2 1 -|',
      ) as RecLine;
      expect(auto.automatic, isTrue);
      expect(auto.floor, isNull);
      expect(auto.tcCode, isNull);
      expect(auto.name, '-');
      expect(auto.note, '');
    });

    test('ACK, STORED, SONUC, ERR, bilinmeyen satır çökmez', () {
      final a = parseMeshLine(
        'ACK 01A7 22222222 F024F9B15A00 39.74600,39.49000 3 Ali',
      ) as AckLine;
      expect(a.hops, 3);
      expect(a.name, 'Ali');
      expect(
        parseMeshLine('STORED 01A7 22222222 F024F9B15A00 - 0'),
        isA<StoredLine>(),
      );
      final s = parseMeshLine('SONUC 482915 HABER_YOK -') as SonucLine;
      expect(s.result, SearchResult.haberYok);
      expect(s.minutesAgo, isNull);
      expect(
        (parseMeshLine('ERR once HELLO') as ErrLine).message,
        'once HELLO',
      );
      expect(parseMeshLine('XYZ 1 2 3'), isA<UnknownLine>());
      expect(parseMeshLine('REC eksik'), isA<UnknownLine>());
    });

    test('Bölünmüş bildirimler tek satıra birleşir', () {
      final buf = MeshLineBuffer();
      expect(buf.add('INFO F0'.codeUnits).toList(), isEmpty);
      expect(buf.add('DE\r\nSENT 0001 2222'.codeUnits).toList(), ['INFO F0DE']);
      expect(buf.add('2222\n'.codeUnits).toList(), ['SENT 0001 22222222']);
    });
  });

  group('Komutlar ve kimlik', () {
    test('SEND: bozuk ipucu - olur, metin 48 bayta kesilir', () {
      expect(
        MeshCommands.send('22222222', 'bozuk', '1,2,3', 0, 'merhaba'),
        'SEND 22222222 - - 0 merhaba',
      );
      expect(
        MeshCommands.send('22222222', 'f024f9b15a00', '39.746,39.49', 1, ''),
        'SEND 22222222 F024F9B15A00 39.74600,39.49000 1',
      );
      final long = MeshCommands.send('22222222', null, null, 0, 'ğ' * 40);
      expect(utf8Length(long.split(' 0 ').last), lessThanOrEqualTo(48));
    });

    test('SOS biçimi protocol.h örneğiyle aynı', () {
      final line = MeshCommands.sos(
        tcCode: '482915',
        closeDigest: '9F3A11C2',
        lat: 39.74713,
        lng: 39.49048,
        accuracyM: 30,
        needs: 0x11,
        people: 2,
        floor: 3,
        time: DateTime.fromMillisecondsSinceEpoch(1765720000 * 1000),
        note: 'sol daire, kapı sıkıştı',
      );
      expect(
        line,
        'SOS YARDIM 482915 9F3A11C2 39.74713,39.49048 30 0011 2 3 1765720000 sol daire, kapı sıkıştı',
      );
      expect(MeshCommands.sos(people: 1), 'SOS YARDIM - - - 0 0000 1 - -');
    });

    test('TC doğrulama, kod 6 hane, kapatma özeti 8 hex', () {
      expect(isValidTc('10000000146'), isTrue);
      expect(isValidTc('10000000147'), isFalse);
      expect(tcCode('10000000146'), matches(RegExp(r'^\d{6}$')));
      final secret = newCloseSecret();
      expect(secret, hasLength(8));
      expect(closeDigest(secret), matches(RegExp(r'^[0-9A-F]{8}$')));
      expect(closeDigest(hexToBytes(bytesToHex(secret))), closeDigest(secret));
    });

    test('QR: bozuk kart/konum ipucu atılır, kişi yine eklenir', () {
      final ok = parseContactQr(
        'acilmesh:1:4AC93586:F024F9918290:39.74000,39.49000:Musa',
      )!;
      expect(ok.card, 'F024F9918290');
      expect(ok.location, '39.74000,39.49000');
      expect(ok.name, 'Musa');
      final bad = parseContactQr('acilmesh:1:4ac93586:XYZ:abc:Ali:Veli')!;
      expect(bad.person, '4AC93586');
      expect(bad.card, isNull);
      expect(bad.location, isNull);
      expect(bad.name, 'Ali:Veli');
      expect(parseContactQr('22222222')!.person, '22222222');
      expect(parseContactQr('00000000'), isNull);
      expect(parseContactQr('merhaba'), isNull);
    });

    test('Ad: boşluk _, en fazla 12 bayt, yarım harf yok', () {
      expect(meshName('Ayşe Nur'), 'Ayşe_Nur');
      expect(utf8Length(meshName('Çağrışımğğğğ')), lessThanOrEqualTo(12));
      expect(meshName('   '), 'Kullanici');
    });
  });

  group('MeshController + sahte kart', () {
    late FakeMeshLink fake;
    late MeshController mesh;
    final acilChanges = <bool>[];

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      fake = FakeMeshLink(delayScale: 0, simulateRescue: false);
      acilChanges.clear();
      mesh = MeshController(
        createReal: () => fake,
        createFake: () => fake,
        autoConnect: false,
        reconnectDelay: const Duration(milliseconds: 10),
        replyTimeout: const Duration(seconds: 2),
      )..onAcilChanged = acilChanges.add;
    });

    tearDown(() => mesh.dispose());

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('Bağlanır, HELLO ile kartını öğrenir, kimlik saklanır', () async {
      expect(await mesh.connect(), isTrue);
      expect(mesh.isConnected, isTrue);
      expect(isPersonId(mesh.personId), isTrue);
      expect(mesh.myCard, 'F0DE00000001'); // en güçlü sinyal
      expect(mesh.info?.name, 'ACIL-DEMO-BINA');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('mesh_person'), mesh.personId);
      expect(prefs.getString('mesh_card'), 'F0DE00000001');
    });

    test('Mesaj: SENT → ACK (✓✓) ve gelen cevap, ipucu güncellenir', () async {
      await mesh.connect();
      mesh.addContact(FakeMeshLink.demoContact, name: 'Zeynep');
      await mesh.sendChat(FakeMeshLink.demoContact, text: 'iyi misin');
      await settle();
      final msgs = mesh.messages(FakeMeshLink.demoContact);
      expect(msgs.first.mine, isTrue);
      expect(msgs.first.state, MsgState.delivered);
      expect(msgs.first.msgId, isNotNull);
      expect(msgs.last.mine, isFalse);
      expect(msgs.last.quick, 2);
      expect(mesh.unread(FakeMeshLink.demoContact), 1);
      expect(mesh.contact(FakeMeshLink.demoContact)!.hintCard, 'F0DE00000002');
    });

    test('Alıcı bağlı değilse STORED (gri ✓✓)', () async {
      await mesh.connect();
      await mesh.sendChat('22222222', quick: 1);
      await settle();
      expect(mesh.messages('22222222').single.state, MsgState.stored);
    });

    test(
      'SOS → SOS_OK, ağ ACİL, AFAD aldı; Kurtarıldım sırla kapanır',
      () async {
        await mesh.connect();
        final err = await mesh.sendSos(
          needs: 0x11,
          people: 2,
          floor: 3,
          note: 'kapı sıkıştı',
        );
        expect(err, isNull);
        await settle();
        expect(mesh.mySos!.delivered, isTrue);
        expect(mesh.mySos!.merkezAldi, isTrue);
        expect(mesh.networkAcil, isTrue);
        expect(acilChanges, [true]);
        final secret = mesh.mySos!.secretHex;

        // Güncelleme aynı sırrı kullanır.
        expect(await mesh.sendSos(needs: 0x10, people: 2), isNull);
        expect(mesh.mySos!.secretHex, secret);

        expect(await mesh.markSafe(), isNull);
        await settle();
        expect(mesh.myStatus, MeshStatus.guvende);
        expect(mesh.mySos!.closed, isTrue);
      },
    );

    test(
      'Kurtarıcı: KURTARICI HELLO\'dan önce, LISTE kayıtları, Aldım',
      () async {
        await mesh.setRescuerMode(true);
        await mesh.connect();
        await settle();
        await mesh.refreshList();
        expect(mesh.records.map((r) => r.person), [
          '2A2A2A2A',
          '3B3B3B3B',
          '4C4C4C4C',
        ]);
        expect(await mesh.aldim('2A2A2A2A'), isNull);
        expect(mesh.records.first.status, MeshStatus.ekipYolda);
        expect(await mesh.aldim('4C4C4C4C'), 'Kişi zaten güvende.');
      },
    );

    test('Yakınını ara: TC koda çevrilir, geçersiz TC karta gitmez', () async {
      await mesh.connect();
      final bad = await mesh.search('12345678901');
      expect(bad.error, isNotNull);
      final r = await mesh.search('10000000146');
      expect(r.error, isNull);
      expect(r.result!.tcCode, tcCode('10000000146'));
    });

    test(
      'Yetkili: yanlış PIN Türkçe hata, doğru PIN ile mod değişir',
      () async {
        await mesh.connect();
        expect(
          await mesh.setNetworkMode(true),
          'Bu işlem için yetkili girişi gerekli.',
        );
        expect(
          await mesh.adminLogin('1111'),
          'PIN yanlış. 4 deneme hakkın kaldı.',
        );
        expect(await mesh.adminLogin('2026'), isNull);
        expect(await mesh.setNetworkMode(true), isNull);
        await settle();
        expect(mesh.networkAcil, isTrue);
        expect(await mesh.setNetworkMode(false), isNull);
        await settle();
        expect(mesh.networkAcil, isFalse);
        expect(acilChanges, [true, false]);
      },
    );

    test(
      'Bağlantı koparsa kendiliğinden yeniden bağlanır ve tekrar HELLO der',
      () async {
        await mesh.connect();
        fake.simulateDrop();
        expect(mesh.state, MeshConnState.reconnecting);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await settle();
        expect(mesh.isConnected, isTrue);
        // HELLO yeniden yapıldıysa kart SEND'i kabul eder.
        await mesh.sendChat('22222222', quick: 1);
        await settle();
        expect(mesh.messages('22222222').single.state, MsgState.stored);
      },
    );

    test(
      'ACİL modda jeton biter: mesaj gönderilemedi, hazır mesaj serbest',
      () async {
        await mesh.connect();
        await mesh.sendSos(needs: 0, people: 1); // ağı ACİL yapar
        await settle();
        for (var i = 0; i < 5; i++) {
          await mesh.sendChat('22222222', text: 'mesaj $i');
          await settle();
        }
        expect(mesh.tokensLeft, 0);
        await mesh.sendChat('22222222', text: 'fazladan');
        await settle();
        expect(mesh.messages('22222222').last.state, MsgState.failed);
        await mesh.sendChat('22222222', quick: 1);
        await settle();
        expect(mesh.messages('22222222').last.state, MsgState.stored);
      },
    );

    test(
      'Kart bağlıyken SOS hem karta hem (internet varsa) sunucuya gider',
      () async {
        final bodies = <Map<String, dynamic>>[];
        mesh.serverReport = (b) async {
          bodies.add(b);
          return true;
        };
        await mesh.connect();
        expect(await mesh.sendSos(needs: 0x11, people: 1), isNull);
        expect(bodies.single['status'], 'NEED_HELP');
        expect(bodies.single['needs'], ['ENKAZ', 'SU']);
        expect(bodies.single['meshId'], mesh.personId);
      },
    );

    test(
      'Kart yokken internet varsa SOS ve Güvendeyim merkeze ulaşır',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final notices = <String>[];
        final m =
            MeshController(createReal: _NoCardLink.new, autoConnect: false)
              ..location = _FixedLocation(const GeoPoint(39.75, 39.49))
              ..serverReport = (b) async {
                bodies.add(b);
                return true;
              };
        final sub = m.notices.listen((n) => notices.add(n.text));

        expect(await m.sendSos(needs: 0x02, people: 1), isNull);
        await Future<void>.delayed(Duration.zero);
        expect(notices.last, contains('internet'));
        expect(bodies.single['lat'], 39.75);
        expect(bodies.single['needs'], ['YARALI']);
        expect(bodies.single['meshId'], hasLength(8));

        // Aktif yardım çağrısı kartta da kapanmalı: kullanıcıya söylenir.
        final safe = await m.markSafe();
        expect(safe, contains('Karta bağlanınca'));
        expect(bodies.last['status'], 'SAFE');

        // İnternet de yoksa Türkçe hata.
        m.serverReport = (_) async => false;
        expect(await m.sendSos(needs: 0x02, people: 1), isNotNull);
        await sub.cancel();
        m.dispose();
      },
    );

    test(
      'Kart yok, SOS yok: Güvendeyim sunucuya gider ve durum güvende olur',
      () async {
        final m = MeshController(
          createReal: _NoCardLink.new,
          autoConnect: false,
        )..serverReport = (_) async => true;
        expect(await m.markSafe(), isNull);
        expect(m.myStatus, MeshStatus.guvende);
        m.dispose();
      },
    );

    test('Kart yoksa ya da izin yoksa çökmez, Türkçe hata verir', () async {
      final m = MeshController(createReal: _NoCardLink.new, autoConnect: false);
      expect(await m.connect(), isFalse);
      expect(m.state, MeshConnState.failed);
      expect(m.error, contains('kart'));
      m.dispose();
    });
  });
  group('Kartın ERR cevabı doğru komuta gider', () {
    test('SEND\'in ERR\'i sohbet mesajını düşürür, sonra gelen arama sonucu bozulmaz', () async {
      SharedPreferences.setMockInitialValues({});
      final link = _ScriptLink();
      final mesh = MeshController(
        createReal: () => link,
        createFake: () => link,
        autoConnect: false,
        replyTimeout: const Duration(seconds: 2),
      );
      addTearDown(mesh.dispose);
      expect(await mesh.connect(), isTrue);

      // Önce SEND (SENT bekliyor), sonra ARA (SONUC bekliyor).
      await mesh.sendChat('22222222', text: 'merhaba');
      const tc = '10000000146';
      expect(isValidTc(tc), isTrue);
      final search = mesh.search(tc);
      await Future<void>.delayed(Duration.zero);

      // Kart sırayla cevaplar: SEND reddedildi, ARA cevaplandı.
      link.push('ERR mesaj hakkin doldu, 240 sn sonra yeni hak');
      link.push('SONUC ${tcCode(tc)} HABER_YOK -');

      final r = await search;
      expect(r.error, isNull);
      expect(r.result?.result, SearchResult.haberYok);
      expect(mesh.messages('22222222').single.state, MsgState.failed);
    });

    test('Bekleyen SEND yokken ERR, bekleyen isteğe gider', () async {
      SharedPreferences.setMockInitialValues({});
      final link = _ScriptLink();
      final mesh = MeshController(
        createReal: () => link,
        createFake: () => link,
        autoConnect: false,
        replyTimeout: const Duration(seconds: 2),
      );
      addTearDown(mesh.dispose);
      expect(await mesh.connect(), isTrue);
      final login = mesh.adminLogin('1111');
      await Future<void>.delayed(Duration.zero);
      link.push('ERR PIN yanlis (4 deneme kaldi)');
      expect(await login, 'PIN yanlış. 4 deneme hakkın kaldı.');
    });
  });
}

class _NoCardLink extends FakeMeshLink {
  @override
  Future<List<CardAd>> scan({
    Duration timeout = const Duration(seconds: 4),
  }) async => const [];
}

class _FixedLocation implements LocationProvider {
  _FixedLocation(this.point);

  final GeoPoint point;

  @override
  final ValueNotifier<LocationStatus> status = ValueNotifier(
    LocationStatus.granted,
  );

  @override
  Future<GeoPoint?> current({Duration timeout = Duration.zero}) async => point;

  @override
  Future<LocationStatus> requestPermission() async => status.value;

  @override
  Future<void> openSettings() async {}
}

/// Cevapları testin elle verdiği kart. Sadece HELLO'ya kendiliğinden ID döner.
class _ScriptLink implements MeshLink {
  final _lines = StreamController<String>.broadcast();
  final _connected = ValueNotifier<bool>(false);
  final sent = <String>[];

  void push(String line) => _lines.add(line);

  @override
  Stream<String> get lines => _lines.stream;
  @override
  ValueListenable<bool> get connected => _connected;
  @override
  bool get isFake => true;
  @override
  Future<MeshPermission> ensureReady() async => MeshPermission.granted;
  @override
  Future<List<CardAd>> scan({Duration timeout = const Duration(seconds: 4)}) async =>
      [FakeMeshLink.cards.first];
  @override
  Future<void> connect(CardAd card) async => _connected.value = true;
  @override
  Future<void> disconnect() async => _connected.value = false;
  @override
  Future<void> sendLine(String line) async {
    sent.add(line);
    if (line.startsWith('HELLO ')) {
      final person = line.split(' ')[1];
      scheduleMicrotask(() => push('ID F0DE00000001 39.74700,39.49100 $person BINA NORMAL'));
    }
  }
  @override
  Future<void> openSettings() async {}
  @override
  void dispose() => _lines.close();
}
