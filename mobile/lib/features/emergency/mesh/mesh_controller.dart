import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/location/location_service.dart';
import 'fake_mesh_link.dart';
import 'identity.dart';
import 'mesh_codec.dart';
import 'mesh_link.dart';
import 'mesh_models.dart';
import 'mesh_protocol.dart';

/// Sınıftaki `tcCode` getter'ı üst düzey fonksiyonu gölgeler; bu yüzden ayrı ad.
String _codeOfTc(String tc11) => tcCode(tc11);

/// Kartla bağlantının durumu.
enum MeshConnState {
  idle,
  preparing,
  scanning,
  connecting,
  connected,
  reconnecting,
  failed,
}

enum MeshNoticeKind { info, success, error, rescue, message }

/// Ekranda kısa süre gösterilecek bilgi (SnackBar / bant).
class MeshNotice {
  const MeshNotice(this.kind, this.text, {this.person});
  final MeshNoticeKind kind;
  final String text;
  final String? person;
}

class _Waiter {
  _Waiter(this.match, this.seq);
  final bool Function(MeshEvent e) match;
  final int seq;
  final completer = Completer<MeshEvent?>();
}

/// İnternetsiz acil durum ağının (LoRa kartları) uygulama tarafı.
///
/// - Karta bağlanır, `HELLO` gönderir, koparsa kendiliğinden yeniden bağlanıp tekrar `HELLO` der.
/// - Karttan gelen her satırı türüne göre işler (sohbet, SOS, kurtarıcı listesi, yetkili).
/// - Kişi kimliği, kişiler, sohbetler ve aktif SOS telefonda saklanır.
/// Ekranlar `MeshScope.of(context)` ile ulaşır ve `ListenableBuilder` ile dinler.
class MeshController extends ChangeNotifier {
  MeshController({
    MeshLink Function()? createReal,
    MeshLink Function()? createFake,
    this.autoConnect = true,
    this.reconnectDelay = const Duration(seconds: 3),
    this.replyTimeout = const Duration(seconds: 6),
    this.pendingTimeout = const Duration(seconds: 12),
    this.location,
  }) : _createReal = createReal ?? BleMeshLink.new,
       _createFake = createFake ?? FakeMeshLink.new;

  /// Testler için: gerçek Bluetooth yerine verilen bağlantıyı kullanır, kendiliğinden bağlanmaz.
  factory MeshController.offline({MeshLink? link}) {
    final l = link ?? FakeMeshLink();
    return MeshController(
      createReal: () => l,
      createFake: () => l,
      autoConnect: false,
    );
  }

  final MeshLink Function() _createReal;
  final MeshLink Function() _createFake;

  /// Kriz modunda Acil ekranı açılınca kendiliğinden karta bağlansın mı.
  final bool autoConnect;
  final Duration reconnectDelay;
  final Duration replyTimeout;

  /// `SENT` gelmeyen mesaj bu süreden sonra "gönderilemedi" sayılır (Tekrar dene çıkar).
  final Duration pendingTimeout;

  /// Ağın modu değişince (kart ACİL dedi / NORMAL dedi). `main.dart` kriz moduna bağlar.
  void Function(bool acil)? onAcilChanged;

  /// SOS'taki GPS konumu için.
  LocationProvider? location;

  /// İnternet varsa yardım / güvendeyim kaydını sunucuya da gönderir
  /// (`POST /api/safety-checks`). Ulaştıysa true. `main.dart` bağlar; testlerde ve
  /// sunucusuz çalışmada null kalır. Kart yokken bile merkez çağrıyı görür.
  Future<bool> Function(Map<String, dynamic> body)? serverReport;

  static const _kPerson = 'mesh_person';
  static const _kName = 'mesh_name';
  static const _kTc = 'mesh_tc_code';
  static const _kCard = 'mesh_card';
  static const _kCardLoc = 'mesh_card_loc';
  static const _kFake = 'mesh_fake';
  static const _kRescuer = 'mesh_rescuer';
  static const _kContacts = 'mesh_contacts';
  static const _kChats = 'mesh_chats';
  static const _kSos = 'mesh_sos';
  static const _kStatus = 'mesh_status';
  static const _maxMessagesPerChat = 100;

  SharedPreferences? _prefs;
  Future<void>? _loading;

  MeshLink? _link;
  StreamSubscription<String>? _lineSub;
  final _notices = StreamController<MeshNotice>.broadcast();
  final _waiters = <_Waiter>[];
  final _awaitingSent = <ChatMessage>[];

  /// Komutların gönderilme sırası. Kart komutları sırayla işler; bir `ERR` her zaman
  /// cevap bekleyen EN ESKİ komuta aittir (bekleyen bir istek de olabilir, SENT bekleyen bir SEND de).
  int _cmdSeq = 0;
  final _sendSeq = Expando<int>('sendSeq');
  final _seenIncoming = <String>{};
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _wantConnected = false;
  Future<bool>? _connecting;
  bool _disposed = false;

  // ---- kimlik ----
  String _person = '';
  String? _customName;
  String? _profileName;
  String? _tcCode;

  // ---- bağlantı ----
  MeshConnState _state = MeshConnState.idle;
  String? _error;
  MeshPermission? _permission;
  List<CardAd> _cards = const [];
  CardAd? _card;
  CardInfo? _info;
  bool _helloDone = false;
  String? _myCard;
  String? _myCardLoc;
  bool _networkAcil = false;
  bool _useFake = false;
  bool _rescuerMode = false;

  // ---- jeton ----
  int? _tokensLeft;
  DateTime? _nextTokenAt;
  bool _onlyQuick = false;

  // ---- sohbet ----
  final Map<String, MeshContact> _contacts = {};
  final Map<String, List<ChatMessage>> _chats = {};
  final Map<String, int> _unread = {};
  String? openChat;

  // ---- SOS ----
  MySos? _mySos;
  MeshStatus? _myStatus;
  int _myStatusBy = 0;

  // ---- kurtarıcı / yetkili ----
  final Map<String, RecLine> _records = {};
  bool _listLoading = false;
  final List<SeenLine> _near = [];
  bool _nearLoading = false;
  bool _admin = false;

  // ===================================================================== okuma

  Stream<MeshNotice> get notices => _notices.stream;
  String get personId => _person;
  String get name => meshName(_customName ?? _profileName ?? 'Kullanici');
  String? get customName => _customName;
  String? get tcCode => _tcCode;
  MeshConnState get state => _state;
  bool get isConnected => _state == MeshConnState.connected && _helloDone;
  bool get isBusy =>
      _state == MeshConnState.preparing ||
      _state == MeshConnState.scanning ||
      _state == MeshConnState.connecting ||
      _state == MeshConnState.reconnecting;
  String? get error => _error;
  MeshPermission? get permission => _permission;
  List<CardAd> get cards => _cards;
  CardAd? get card => _card;
  CardInfo? get info => _info;
  String? get myCard => _myCard;
  String? get myCardLocation => _myCardLoc;
  bool get networkAcil => _networkAcil;
  bool get useFake => _useFake;
  bool get rescuerMode => _rescuerMode;
  bool get isAdmin => _admin;
  int? get tokensLeft => _networkAcil ? _tokensLeft : null;
  bool get onlyQuick => _networkAcil && _onlyQuick;

  /// Yeni mesaj hakkına kalan saniye (ACİL modda).
  int? get secondsToNextToken {
    final at = _nextTokenAt;
    if (at == null || !_networkAcil) return null;
    final s = at.difference(DateTime.now()).inSeconds;
    return s > 0 ? s : null;
  }

  List<MeshContact> get contacts {
    final list = _contacts.values.toList();
    DateTime last(MeshContact c) {
      final m = _chats[c.person];
      return m == null || m.isEmpty ? c.updatedAt : m.last.at;
    }

    list.sort((a, b) => last(b).compareTo(last(a)));
    return list;
  }

  MeshContact? contact(String person) => _contacts[person];
  List<ChatMessage> messages(String person) =>
      List.unmodifiable(_chats[person] ?? const []);
  int unread(String person) => _unread[person] ?? 0;
  int get totalUnread => _unread.values.fold(0, (a, b) => a + b);

  MySos? get mySos => _mySos;
  bool get hasActiveSos => _mySos != null && !_mySos!.closed;
  MeshStatus? get myStatus => _myStatus ?? _mySos?.status;
  int get myStatusBy => _myStatusBy;

  /// Kurtarıcı listesi: önce tehlikede, sonra bilinmiyor, sonra güvende; grupta en yeni üstte.
  List<RecLine> get records {
    final list = _records.values.toList()
      ..sort((a, b) {
        final g = a.status.group.compareTo(b.status.group);
        return g != 0 ? g : a.minutesAgo.compareTo(b.minutesAgo);
      });
    return list;
  }

  bool get listLoading => _listLoading;
  List<SeenLine> get near => List.unmodifiable(_near);
  bool get nearLoading => _nearLoading;

  /// Kişi kodu QR'ı (`acilmesh:1:...`).
  String get myQr => contactQr(_person, _myCard, _myCardLoc, name);

  MeshLink get _l =>
      _link ??= _attach(_useFake ? _createFake() : _createReal());

  // ===================================================================== başlangıç

  /// Kayıtlı bilgileri yükler (bir kez). Kişi kimliği ilk açılışta üretilir.
  Future<void> init() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      var person = p.getString(_kPerson);
      if (person == null || !isPersonId(person)) {
        person = newPersonId();
        await p.setString(_kPerson, person);
      }
      _person = person;
      _customName = p.getString(_kName);
      _tcCode = p.getString(_kTc);
      _myCard = p.getString(_kCard);
      _myCardLoc = p.getString(_kCardLoc);
      _useFake = p.getBool(_kFake) ?? false;
      _rescuerMode = p.getBool(_kRescuer) ?? false;
      final st = p.getString(_kStatus);
      _myStatus = st == null ? null : MeshStatus.fromCode(st);

      final contactsRaw = p.getString(_kContacts);
      if (contactsRaw != null) {
        for (final j in jsonDecode(contactsRaw) as List) {
          final c = MeshContact.fromJson(Map<String, dynamic>.from(j as Map));
          if (isPersonId(c.person)) _contacts[c.person] = c;
        }
      }
      final chatsRaw = p.getString(_kChats);
      if (chatsRaw != null) {
        final m = jsonDecode(chatsRaw) as Map;
        m.forEach((k, v) {
          _chats['$k'] = [
            for (final j in v as List)
              ChatMessage.fromJson(Map<String, dynamic>.from(j as Map)),
          ];
        });
      }
      final sosRaw = p.getString(_kSos);
      if (sosRaw != null) {
        _mySos = MySos.fromJson(
          Map<String, dynamic>.from(jsonDecode(sosRaw) as Map),
        );
      }
    } catch (e) {
      // Bozuk kayıt demoyu çökertmesin: boş başla, kimlik yoksa üret.
      debugPrint('mesh: kayıt okunamadı: $e');
      if (_person.isEmpty) _person = newPersonId();
    }
    _notify();
  }

  /// Kayıt ekranındaki ad (kullanıcı ayrıca ad girmediyse ağda bu görünür).
  void setProfileName(String? firstName) {
    if (_profileName == firstName) return;
    _profileName = firstName;
  }

  void setCustomName(String? value) {
    final v = value?.trim();
    _customName = v == null || v.isEmpty ? null : v;
    if (_customName == null) {
      _prefs?.remove(_kName);
    } else {
      _prefs?.setString(_kName, _customName!);
    }
    _notify();
  }

  /// TC kimlik numarası telefona yazılmaz: sadece 6 haneli kodu saklanır.
  /// Geçersiz numarada false döner.
  bool setTc(String? tc) {
    if (tc == null || tc.trim().isEmpty) {
      _tcCode = null;
      _prefs?.remove(_kTc);
      _notify();
      return true;
    }
    if (!isValidTc(tc.trim())) return false;
    _tcCode = _codeOfTc(tc.trim());
    _prefs?.setString(_kTc, _tcCode!);
    _notify();
    return true;
  }

  Future<void> setUseFake(bool value) async {
    if (_useFake == value) return;
    await disconnect();
    _detach();
    _useFake = value;
    _prefs?.setBool(_kFake, value);
    _cards = const [];
    _info = null;
    _notify();
  }

  Future<void> setRescuerMode(bool value) async {
    if (_rescuerMode == value) return;
    _rescuerMode = value;
    _prefs?.setBool(_kRescuer, value);
    _notify();
    if (value && isConnected) {
      // KURTARICI bu bağlantıya yeni SOS'ları anında getirir. (Toplanma kartı için asıl önemli
      // olan HELLO'dan önce gitmesi; bir sonraki bağlantıda öyle gider.)
      await _send(MeshCommands.kurtarici);
      await refreshList();
    }
  }

  // ===================================================================== bağlantı

  MeshLink _attach(MeshLink link) {
    _lineSub = link.lines.listen(_onLine);
    link.connected.addListener(_onConnectedChanged);
    return link;
  }

  void _detach() {
    final l = _link;
    if (l == null) return;
    _lineSub?.cancel();
    _lineSub = null;
    l.connected.removeListener(_onConnectedChanged);
    l.dispose();
    _link = null;
  }

  /// İzinleri ister, en yakın kartı bulur, bağlanır ve `HELLO` gönderir.
  /// [card] verilirse tarama yapmadan ona bağlanır. Başarılıysa true.
  Future<bool> connect({CardAd? card}) {
    return _connecting ??= _connect(card)
        .whenComplete(() => _connecting = null);
  }

  Future<bool> _connect(CardAd? target) async {
    await init();
    _wantConnected = true;
    _reconnectTimer?.cancel();
    _error = null;
    _setState(MeshConnState.preparing);
    try {
      final p = await _l.ensureReady();
      _permission = p;
      if (p != MeshPermission.granted) {
        _wantConnected = false;
        _error = switch (p) {
          MeshPermission.bluetoothOff =>
            'Bluetooth kapalı. Kartlara bağlanmak için Bluetooth\'u aç.',
          MeshPermission.permanentlyDenied => 'Bluetooth ve konum izni kapalı. Ayarlardan "Yakındaki cihazlar" ve "Konum" iznini ver.',
          MeshPermission.unsupported =>
            'Bu cihaz Bluetooth Low Energy desteklemiyor.',
          _ => 'Kartlara bağlanmak için Bluetooth ve konum izni gerekli.',
        };
        _setState(MeshConnState.failed);
        return false;
      }

      var chosen = target;
      if (chosen == null) {
        _setState(MeshConnState.scanning);
        _cards = await _l.scan();
        if (_cards.any((c) => c.acil)) _setNetworkAcil(true);
        if (_cards.isEmpty) {
          _wantConnected = false;
          _error =
              'Yakında acil durum kartı bulunamadı. Kartın açık olduğundan ve yakında '
              'olduğundan emin ol, sonra tekrar dene.';
          _setState(MeshConnState.failed);
          return false;
        }
        chosen = _cards.first; // en güçlü sinyal = en yakın kart
      } else if (chosen.acil) {
        _setNetworkAcil(true);
      }

      _setState(MeshConnState.connecting);
      if (!await _openWithRetry(chosen)) {
        _wantConnected = false;
        _error =
            'Karta bağlanılamadı. Kart dolu olabilir (aynı anda en fazla 4 telefon). '
            'Biraz sonra tekrar dene ya da başka bir karta yaklaş.';
        _setState(MeshConnState.failed);
        return false;
      }
      _card = chosen;
      final ok = await _handshake();
      if (!ok) {
        _error = 'Kart cevap vermedi. Tekrar dene.';
        await _l.disconnect();
        _wantConnected = false;
        _setState(MeshConnState.failed);
        return false;
      }
      _reconnectAttempts = 0;
      return true;
    } catch (e) {
      debugPrint('mesh: bağlantı hatası: $e');
      _wantConnected = false;
      _error = 'Bağlantı kurulamadı. Tekrar dene.';
      _setState(MeshConnState.failed);
      return false;
    }
  }

  /// Kart doluysa (5. telefon reddedilir) birkaç saniye arayla tekrar dener.
  Future<bool> _openWithRetry(CardAd card, {int attempts = 3}) async {
    for (var i = 0; i < attempts; i++) {
      try {
        await _l.connect(card);
        return true;
      } catch (e) {
        debugPrint('mesh: bağlanma denemesi ${i + 1} başarısız: $e');
        if (i < attempts - 1) {
          _emitNotice(
            MeshNotice(
              MeshNoticeKind.info,
              'Kart dolu olabilir, birazdan tekrar deneniyor…',
            ),
          );
          await Future<void>.delayed(reconnectDelay);
          if (!_wantConnected || _disposed) return false;
        }
      }
    }
    return false;
  }

  /// Bluetooth/konum izni reddedildiyse uygulama izin ayarlarını açar.
  Future<void> openSettings() => _l.openSettings();

  bool _scanningOnly = false;
  bool get scanningCards => _scanningOnly;

  /// Bağlanmadan sadece yakındaki kartları listeler ("Kart seç" ekranı için).
  Future<List<CardAd>> scanCards() async {
    await init();
    if (_scanningOnly) return _cards;
    _scanningOnly = true;
    _notify();
    try {
      final p = await _l.ensureReady();
      _permission = p;
      if (p != MeshPermission.granted) return const [];
      _cards = await _l.scan();
      if (_cards.any((c) => c.acil)) _setNetworkAcil(true);
      return _cards;
    } catch (e) {
      debugPrint('mesh: tarama hatası: $e');
      return const [];
    } finally {
      _scanningOnly = false;
      _notify();
    }
  }

  /// Kurtarıcı modunda önce KURTARICI (toplanma kartı kurtarıcıyı "güvende" işaretlemesin),
  /// sonra HELLO. Kart, sen yokken gelen mesajları HELLO'dan hemen sonra teslim eder.
  Future<bool> _handshake() async {
    _helloDone = false;
    _admin = false;
    _awaitingSent.clear();
    if (_rescuerMode) await _send(MeshCommands.kurtarici);
    final reply = await _request(
      MeshCommands.hello(
        _person,
        name,
        prevCard: _myCard,
        prevLocation: _myCardLoc,
      ),
      (e) => e is IdLine,
    );
    if (reply is! IdLine) return false;
    _helloDone = true;
    _setState(MeshConnState.connected);
    if (_rescuerMode) unawaited(refreshList());
    if (_networkAcil) unawaited(_send(MeshCommands.jeton));
    return true;
  }

  Future<void> disconnect() async {
    _wantConnected = false;
    _reconnectTimer?.cancel();
    _helloDone = false;
    _admin = false;
    if (_link != null) await _l.disconnect();
    _setState(MeshConnState.idle);
  }

  void _onConnectedChanged() {
    final up = _link?.connected.value ?? false;
    if (up) return;
    // Kendi başlattığımız bağlanma sırasında da false olur: o durumda karışma.
    if (_state != MeshConnState.connected) return;
    _helloDone = false;
    _admin = false;
    if (_wantConnected) {
      _setState(MeshConnState.reconnecting);
      _scheduleReconnect();
    } else {
      _setState(MeshConnState.idle);
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(reconnectDelay, _reconnect);
  }

  Future<void> _reconnect() async {
    if (!_wantConnected || _disposed || _connecting != null) return;
    _reconnectAttempts++;
    final card = _card;
    var ok = false;
    if (card != null && _reconnectAttempts <= 3) {
      // Önce aynı karta (bekleyen mesajlar orada).
      ok = await (_connecting ??= _reopen(card)
          .whenComplete(() => _connecting = null));
    } else {
      ok = await connect(); // kart uzaklaştıysa yeniden tara
      if (!ok) _wantConnected = true;
    }
    if (ok) {
      _reconnectAttempts = 0;
      return;
    }
    if (_reconnectAttempts >= 6) {
      _wantConnected = false;
      _error = 'Kartla bağlantı koptu. "Karta bağlan" ile tekrar dene.';
      _setState(MeshConnState.failed);
      return;
    }
    _setState(MeshConnState.reconnecting);
    _scheduleReconnect();
  }

  Future<bool> _reopen(CardAd card) async {
    try {
      await _l.connect(card);
      return await _handshake();
    } catch (e) {
      debugPrint('mesh: yeniden bağlanma başarısız: $e');
      return false;
    }
  }

  /// Komut göndermeden önce: bağlı değilse bağlanır, HELLO yapılmadıysa yapar.
  Future<bool> _ensureSession() async {
    if (isConnected) return true;
    if (_connecting != null) return await _connecting!;
    return connect();
  }

  // ===================================================================== gönderme

  Future<bool> _send(String line) async {
    try {
      await _l.sendLine(line);
      return true;
    } catch (e) {
      debugPrint('mesh: yazılamadı ($line): $e');
      return false;
    }
  }

  /// Komutu gönderir ve [match]'e uyan cevabı (ya da `ERR`'i) bekler. Zaman aşımında null.
  Future<MeshEvent?> _request(
    String line,
    bool Function(MeshEvent e) match, {
    Duration? timeout,
  }) async {
    final w = _Waiter(match, ++_cmdSeq);
    _waiters.add(w);
    if (!await _send(line)) {
      _waiters.remove(w);
      return null;
    }
    return w.completer.future.timeout(
      timeout ?? replyTimeout,
      onTimeout: () {
        _waiters.remove(w);
        return null;
      },
    );
  }

  // ---- sohbet ----

  /// Kişi ekler (QR / elle). Varsa adını ve ipucunu günceller.
  MeshContact addContact(
    String person, {
    String? name,
    String? card,
    String? location,
  }) {
    final c = _contacts.putIfAbsent(
      person,
      () => MeshContact(person: person, name: name ?? '-'),
    );
    if (name != null && name != '-' && name.isNotEmpty) c.name = name;
    _updateHint(c, card, location);
    _saveContacts();
    _notify();
    return c;
  }

  void removeContact(String person) {
    _contacts.remove(person);
    _chats.remove(person);
    _unread.remove(person);
    _saveContacts();
    _saveChats();
    _notify();
  }

  void markRead(String person) {
    if (_unread.remove(person) != null) _notify();
  }

  /// Sohbet mesajı gönderir. [quick] hazır mesaj kodu (§9); metin boşsa jeton harcamaz.
  Future<void> sendChat(
    String person, {
    String text = '',
    int quick = 0,
  }) async {
    final t = truncateUtf8(text.replaceAll('\n', ' ').trim(), meshTextMaxBytes);
    if (t.isEmpty && quick == 0) return;
    final msg = ChatMessage(
      person: person,
      mine: true,
      text: t,
      quick: quick,
      state: MsgState.pending,
    );
    _addMessage(msg);
    if (!_contacts.containsKey(person)) addContact(person);
    _notify();

    if (!await _ensureSession()) {
      _fail(msg);
      return;
    }
    final c = _contacts[person];
    _awaitingSent.add(msg);
    _sendSeq[msg] = ++_cmdSeq;
    final ok = await _send(
      MeshCommands.send(person, c?.hintCard, c?.hintLocation, quick, t),
    );
    if (!ok) {
      _awaitingSent.remove(msg);
      _fail(msg);
      return;
    }
    Timer(pendingTimeout, () {
      if (msg.state == MsgState.pending) {
        _awaitingSent.remove(msg);
        _fail(msg);
      }
    });
  }

  /// "Ulaşılamadı" / "gönderilemedi" mesajını yeniden gönderir.
  Future<void> retry(ChatMessage msg) async {
    _chats[msg.person]?.remove(msg);
    await sendChat(msg.person, text: msg.text, quick: msg.quick);
  }

  void _fail(ChatMessage msg) {
    msg.state = MsgState.failed;
    _saveChats();
    _notify();
  }

  void _addMessage(ChatMessage m) {
    final list = _chats.putIfAbsent(m.person, () => []);
    list.add(m);
    if (list.length > _maxMessagesPerChat) {
      list.removeRange(0, list.length - _maxMessagesPerChat);
    }
    _saveChats();
  }

  ChatMessage? _findMine(String person, String msgId) {
    final list = _chats[person];
    if (list == null) return null;
    for (final m in list.reversed) {
      if (m.mine && m.msgId == msgId) return m;
    }
    return null;
  }

  void _updateHint(MeshContact c, String? card, String? location) {
    final hc = cleanCardHint(card);
    if (hc == null) return; // ipucu kart olmadan konum tek başına işe yaramaz
    c.hintCard = hc;
    c.hintLocation = cleanLocationHint(location);
    c.updatedAt = DateTime.now();
  }

  Future<void> queryTokens() async {
    if (isConnected) await _send(MeshCommands.jeton);
  }

  // ---- SOS ----

  /// Yardım çağrısı gönderir (ya da aktif SOS'u günceller). Hata yoksa null, varsa Türkçe metin.
  Future<String?> sendSos({
    required int needs,
    required int people,
    int? floor,
    String note = '',
  }) async {
    await init();
    final active = hasActiveSos;
    // Aynı SOS'u güncellerken aynı kapatma sırrı; yeni SOS'ta yenisi.
    final secret = active ? _mySos!.secretHex : bytesToHex(newCloseSecret());
    final sos = active
        ? (_mySos!
            ..needs = needs
            ..people = people
            ..floor = floor
            ..note = note)
        : MySos(
            secretHex: secret,
            needs: needs,
            people: people,
            floor: floor,
            note: note,
          );
    _mySos = sos;
    _myStatus = MeshStatus.yardim;
    _saveSos(); // sır kaybolmasın: göndermeden önce sakla
    _notify();

    // GPS ve bağlantı aynı anda: GPS en fazla 10 sn beklenir, yoksa `-` gider.
    final locFuture = _currentLocation(const Duration(seconds: 10));
    // İnternet yolu kartı beklemez: konum gelir gelmez sunucuya da gider.
    final serverFuture = locFuture.then(
      (loc) => _reportToServer('NEED_HELP', loc, needCodesFromMask(needs)),
    );
    final connected = await _ensureSession();
    final loc = await locFuture;
    if (!connected) {
      if (await serverFuture) {
        _emitNotice(
          MeshNotice(
            MeshNoticeKind.info,
            'Karta bağlanılamadı ama yardım çağrın internet üzerinden merkeze ulaştı. '
            'Kart bulunca tekrar gönder, kurtarıcılar da görsün.',
          ),
        );
        return null;
      }
      return _error ?? 'Karta bağlanılamadı.';
    }

    final reply = await _request(
      MeshCommands.sos(
        tcCode: _tcCode,
        closeDigest: closeDigest(hexToBytes(secret)),
        lat: loc?.lat,
        lng: loc?.lng,
        accuracyM: loc?.accuracyM?.round() ?? 0,
        needs: needs,
        people: people,
        floor: floor,
        time: DateTime.now(),
        note: note,
      ),
      (e) => e is SosOkLine,
    );
    if (reply is SosOkLine) return null;
    final viaServer = await serverFuture;
    if (reply is ErrLine) {
      final err = translateCardError(reply.message) ?? 'İşlem yapılamadı.';
      return viaServer ? '$err Yardım çağrın internetle merkeze ulaştı.' : err;
    }
    return viaServer
        ? 'Kart cevap vermedi ama yardım çağrın internetle merkeze ulaştı. Kartla tekrar gönder.'
        : 'Kart cevap vermedi. Yardım çağrın telefonda kayıtlı, tekrar gönder.';
  }

  /// "Kurtarıldım / Güvendeyim". Aktif SOS varsa kapatma sırrı gider.
  Future<String?> markSafe() async {
    await init();
    final serverFuture = _currentLocation(const Duration(seconds: 5))
        .then((loc) => _reportToServer('SAFE', loc, const []));
    if (!await _ensureSession()) {
      if (await serverFuture) {
        if (!hasActiveSos) {
          _setMyStatus(MeshStatus.guvende, 1);
          _emitNotice(
            MeshNotice(
              MeshNoticeKind.success,
              'Güvende olduğun internet üzerinden merkeze iletildi.',
            ),
          );
          return null;
        }
        return 'Merkeze "güvendeyim" iletildi. Karta bağlanınca tekrar bas ki '
            'yardım çağrın kurtarıcıların listesinden de düşsün.';
      }
      return _error ?? 'Karta bağlanılamadı.';
    }
    final secret = hasActiveSos ? _mySos!.secretHex : null;
    final reply = await _request(
      MeshCommands.safe(secret),
      (e) => e is OkLine && e.what.startsWith('GUVENDE'),
    );
    if (reply is OkLine) {
      _setMyStatus(MeshStatus.guvende, 1);
      return null;
    }
    if (reply is ErrLine) {
      return translateCardError(reply.message) ?? 'İşlem yapılamadı.';
    }
    return 'Kart cevap vermedi. Tekrar dene.';
  }

  Future<GeoPoint?> _currentLocation(Duration timeout) async {
    try {
      return await location?.current(timeout: timeout);
    } catch (_) {
      return null;
    }
  }

  /// Sunucuya kayıt; hata fırlatmaz. `meshId` sayesinde sunucu bu kaydı MERKEZ kartından
  /// gelen kayıtla aynı kişi sayar (çift sayım olmaz).
  Future<bool> _reportToServer(
    String status,
    GeoPoint? loc,
    List<String> needs,
  ) async {
    final report = serverReport;
    if (report == null) return false;
    try {
      return await report({
        'status': status,
        'lat': loc?.lat,
        'lng': loc?.lng,
        'needs': needs,
        if (_person.isNotEmpty) 'meshId': _person,
      });
    } catch (_) {
      return false;
    }
  }

  /// Kapanmış SOS kartını ekrandan kaldırır.
  void clearSos() {
    _mySos = null;
    _prefs?.remove(_kSos);
    _notify();
  }

  void _setMyStatus(MeshStatus status, int by) {
    _myStatus = status;
    _myStatusBy = by;
    _prefs?.setString(_kStatus, status.code);
    final s = _mySos;
    if (s != null) {
      s.status = status;
      s.changedBy = by;
      _saveSos();
    }
    _notify();
  }

  // ---- kurtarıcı ----

  Future<void> refreshList() async {
    if (!await _ensureSession()) return;
    _records.clear();
    _listLoading = true;
    _notify();
    await _request(
      MeshCommands.liste,
      (e) => e is ListEndLine,
      timeout: const Duration(seconds: 10),
    );
    _listLoading = false;
    _notify();
  }

  /// "Aldım (ekip yolda)". Hata yoksa null.
  Future<String?> aldim(String person) async {
    if (!await _ensureSession()) return _error ?? 'Karta bağlanılamadı.';
    final reply = await _request(
      MeshCommands.aldim(person),
      (e) => e is OkLine && e.what == 'ALDIM',
    );
    if (reply is OkLine) {
      final r = _records[person];
      if (r != null && r.status != MeshStatus.guvende) {
        _records[person] = _withStatus(r, MeshStatus.ekipYolda);
      }
      _notify();
      return null;
    }
    if (reply is ErrLine) {
      return translateCardError(reply.message) ?? 'İşlem yapılamadı.';
    }
    return 'Kart cevap vermedi. Tekrar dene.';
  }

  Future<void> refreshNear() async {
    if (!await _ensureSession()) return;
    _near.clear();
    _nearLoading = true;
    _notify();
    await _request(
      MeshCommands.yakin,
      (e) => e is NearEndLine,
      timeout: const Duration(seconds: 8),
    );
    _nearLoading = false;
    _notify();
  }

  // ---- yakınını ara ----

  /// TC'yi koda çevirip sorar. TC hiçbir yere yazılmaz.
  Future<({SonucLine? result, String? error})> search(String tc11) async {
    if (!isValidTc(tc11)) {
      return (result: null, error: 'Geçerli bir TC kimlik numarası gir.');
    }
    if (!await _ensureSession()) {
      return (result: null, error: _error ?? 'Karta bağlanılamadı.');
    }
    final code = _codeOfTc(tc11);
    final reply = await _request(
      MeshCommands.ara(code),
      (e) => e is SonucLine && e.tcCode == code,
    );
    if (reply is SonucLine) return (result: reply, error: null);
    if (reply is ErrLine) {
      return (
        result: null,
        error: translateCardError(reply.message) ?? 'İşlem yapılamadı.',
      );
    }
    return (result: null, error: 'Kart cevap vermedi. Tekrar dene.');
  }

  // ---- yetkili ----

  Future<String?> adminLogin(String pin) async {
    if (!await _ensureSession()) return _error ?? 'Karta bağlanılamadı.';
    final reply = await _request(
      MeshCommands.yetkili(pin),
      (e) => e is OkLine && e.what == 'YETKILI',
    );
    if (reply is OkLine) {
      _admin = true;
      _notify();
      return null;
    }
    if (reply is ErrLine) {
      return translateCardError(reply.message) ?? 'İşlem yapılamadı.';
    }
    return 'Kart cevap vermedi. Tekrar dene.';
  }

  Future<String?> _adminCommand(String line, String okWhat) async {
    if (!isConnected) return 'Karta bağlı değilsin.';
    if (!_admin) return 'Bu işlem için yetkili girişi gerekli.';
    final reply = await _request(
      line,
      (e) => e is OkLine && e.what.startsWith(okWhat),
    );
    if (reply is OkLine) return null;
    if (reply is ErrLine) {
      return translateCardError(reply.message) ?? 'İşlem yapılamadı.';
    }
    return 'Kart cevap vermedi. Tekrar dene.';
  }

  Future<String?> setNetworkMode(bool acil) =>
      _adminCommand(MeshCommands.mod(acil), 'MOD');
  Future<String?> closeRecord(String person) =>
      _adminCommand(MeshCommands.kapat(person), 'KAPAT');

  Future<String?> markSeen(String tc11) {
    if (!isValidTc(tc11)) {
      return Future.value('Geçerli bir TC kimlik numarası gir.');
    }
    return _adminCommand(MeshCommands.goruldu(_codeOfTc(tc11)), 'GORULDU');
  }

  Future<String?> setupRole(CardRole role) =>
      _adminCommand(MeshCommands.kurRol(role), 'KUR');
  Future<String?> setupName(String name) =>
      _adminCommand(MeshCommands.kurAd(name), 'KUR');
  Future<String?> setupLocation(double lat, double lng) =>
      _adminCommand(MeshCommands.kurKonum(lat, lng), 'KUR');

  // ===================================================================== gelen satırlar

  void _onLine(String raw) {
    final e = parseMeshLine(raw);
    var handledByWaiter = false;
    try {
      _handle(e);
    } catch (err) {
      debugPrint('mesh: satır işlenemedi ($raw): $err');
    }
    if (e is ErrLine) {
      // ERR, cevap bekleyen en eski komuta aittir: SENT bekleyen SEND daha eskiyse onundur.
      final oldestWaiter = _waiters.isEmpty
          ? null
          : _waiters.reduce((a, b) => a.seq <= b.seq ? a : b);
      final oldestSend = _awaitingSent.isEmpty ? null : _sendSeq[_awaitingSent.first];
      final forSend = oldestSend != null &&
          (oldestWaiter == null || oldestSend < oldestWaiter.seq);
      if (oldestWaiter != null && !forSend) {
        _waiters.remove(oldestWaiter);
        if (!oldestWaiter.completer.isCompleted) oldestWaiter.completer.complete(e);
        handledByWaiter = true;
      }
    } else {
      for (final w in List.of(_waiters)) {
        if (w.match(e)) {
          _waiters.remove(w);
          if (!w.completer.isCompleted) w.completer.complete(e);
          handledByWaiter = true;
          break;
        }
      }
    }
    if (e is ErrLine && !handledByWaiter) _onUnhandledError(e.message);
    _notify();
  }

  void _handle(MeshEvent e) {
    switch (e) {
      case InfoLine():
        _info = CardInfo.fromLine(e);
        _setNetworkAcil(e.acil, authoritative: true);
      case IdLine():
        if (e.person != _person) return;
        if (isCardId(e.card)) {
          _myCard = e.card;
          _myCardLoc = cleanLocationHint(e.location);
          _prefs?.setString(_kCard, e.card);
          if (_myCardLoc == null) {
            _prefs?.remove(_kCardLoc);
          } else {
            _prefs?.setString(_kCardLoc, _myCardLoc!);
          }
        }
        _setNetworkAcil(e.acil, authoritative: true);
      case SentLine():
        for (final m in _awaitingSent) {
          if (m.person == e.person) {
            _awaitingSent.remove(m);
            m
              ..msgId = e.msgId
              ..state = MsgState.sent;
            _saveChats();
            break;
          }
        }
      case StoredLine():
        final m = _findMine(e.person, e.msgId);
        if (m != null && m.state != MsgState.delivered) {
          m
            ..state = MsgState.stored
            ..hops = e.hops;
        }
        final c = _contacts[e.person];
        if (c != null) _updateHint(c, e.card, e.location);
        _saveChats();
        _saveContacts();
      case AckLine():
        final m = _findMine(e.person, e.msgId);
        if (m != null) {
          m
            ..state = MsgState.delivered
            ..hops = e.hops;
        }
        final c = _contacts[e.person];
        if (c != null) {
          _updateHint(c, e.card, e.location);
          if (c.name == '-' && e.name != '-') c.name = e.name;
        }
        _saveChats();
        _saveContacts();
      case TimeoutLine():
        final m = _findMine(e.person, e.msgId);
        if (m != null && m.state != MsgState.delivered) {
          m.state = MsgState.timeout;
        }
        _saveChats();
      case MsgLine():
        if (!_seenIncoming.add('${e.from}:${e.msgId}')) {
          return; // aynı mesaj iki kez gelmesin
        }
        if (_seenIncoming.length > 500) {
          _seenIncoming.remove(_seenIncoming.first);
        }
        final isNew = !_contacts.containsKey(e.from);
        final c = _contacts.putIfAbsent(
          e.from,
          () => MeshContact(person: e.from, name: e.name),
        );
        if (c.name == '-' && e.name != '-') c.name = e.name;
        _updateHint(c, e.card, e.location);
        _addMessage(
          ChatMessage(
            person: e.from,
            mine: false,
            text: e.text,
            quick: e.quick,
            hops: e.hops,
          ),
        );
        _saveContacts();
        if (openChat != e.from) {
          _unread[e.from] = (_unread[e.from] ?? 0) + 1;
          final who = displayName(c.name);
          _emitNotice(
            MeshNotice(
              MeshNoticeKind.message,
              isNew
                  ? 'Yeni kişiden mesaj: $who (${e.from})'
                  : 'Yeni mesaj: $who',
              person: e.from,
            ),
          );
        }
      case JetonLine():
        _tokensLeft = e.left;
        _nextTokenAt = e.nextSeconds > 0
            ? DateTime.now().add(Duration(seconds: e.nextSeconds))
            : null;
        if (e.left > 0) _onlyQuick = false;
      case SosOkLine():
        final s = _mySos;
        if (s != null) {
          s
            ..delivered = true
            ..version = e.version
            ..status = MeshStatus.yardim;
          _saveSos();
        }
      case MerkezAldiLine():
        if (e.person == _person && _mySos != null) {
          _mySos!.merkezAldi = true;
          _saveSos();
          _emitNotice(
            const MeshNotice(
              MeshNoticeKind.success,
              'Yardım çağrın AFAD merkezine ulaştı.',
            ),
          );
        }
      case DurumLine():
        if (e.person == _person) {
          _setMyStatus(e.status, e.by);
          if (e.status == MeshStatus.ekipYolda) {
            _emitNotice(
              const MeshNotice(
                MeshNoticeKind.rescue,
                'Bir kurtarma ekibi sana doğru geliyor.',
              ),
            );
          } else if (e.status == MeshStatus.guvende && e.by == 4) {
            _emitNotice(
              const MeshNotice(
                MeshNoticeKind.success,
                'Toplanma alanında güvende olarak işaretlendin.',
              ),
            );
          }
        }
        final r = _records[e.person];
        if (r != null) _records[e.person] = _withStatus(r, e.status);
      case RecLine():
        final old = _records[e.person];
        if (old == null || e.version >= old.version) _records[e.person] = e;
      case ListEndLine():
        _listLoading = false;
      case SeenLine():
        _near.removeWhere((s) => s.person == e.person);
        _near.add(e);
      case NearEndLine():
        _nearLoading = false;
      case ModLine():
        _setNetworkAcil(e.acil, authoritative: true);
        if (e.acil) _send(MeshCommands.jeton);
      case SonucLine() || OkLine() || ErrLine():
        break;
      case UnknownLine():
        debugPrint('mesh: bilinmeyen satır: ${e.raw}');
    }
  }

  /// Bir komutu beklemeyen ERR (çoğunlukla SEND'in cevabı).
  void _onUnhandledError(String message) {
    if (message.startsWith('once HELLO')) {
      // Kart bizi tanımıyor (yeniden başlamış olabilir): HELLO'yu kendiliğinden tekrarla.
      _helloDone = false;
      unawaited(_handshake());
      for (final m in List.of(_awaitingSent)) {
        _awaitingSent.remove(m);
        m.state = MsgState.failed;
      }
      _saveChats();
      return;
    }
    // SEND cevabı: SENT almamış en eski mesaj gönderilemedi.
    if (_awaitingSent.isNotEmpty) {
      final m = _awaitingSent.removeAt(0);
      m.state = MsgState.failed;
      _saveChats();
    }
    if (message.startsWith('kanal cok yogun')) _onlyQuick = true;
    final hak = RegExp(r'mesaj hakkin doldu, (\d+) sn').firstMatch(message);
    if (hak != null) {
      _tokensLeft = 0;
      _nextTokenAt = DateTime.now().add(
        Duration(seconds: int.parse(hak.group(1)!)),
      );
    }
    final text = translateCardError(message);
    if (text != null) _emitNotice(MeshNotice(MeshNoticeKind.error, text));
  }

  /// Ağın modu. NORMAL görmek krizi kapatma kararını `main.dart`'a bırakır (sunucu da NORMAL mi).
  /// [authoritative]: kartın kendi söylediği mod (INFO / ID / MOD). Reklamdan sadece ACİL alınır.
  void _setNetworkAcil(bool acil, {bool authoritative = false}) {
    if (_networkAcil == acil) return;
    if (!acil && !authoritative) return;
    _networkAcil = acil;
    if (!acil) {
      _onlyQuick = false;
      _tokensLeft = null;
      _nextTokenAt = null;
    }
    onAcilChanged?.call(acil);
  }

  RecLine _withStatus(RecLine r, MeshStatus status) => RecLine(
    person: r.person,
    status: status,
    version: r.version,
    tcCode: r.tcCode,
    buildingCard: r.buildingCard,
    buildingLocation: r.buildingLocation,
    gps: r.gps,
    accuracyM: r.accuracyM,
    needs: r.needs,
    people: r.people,
    floor: r.floor,
    minutesAgo: r.minutesAgo,
    hops: r.hops,
    automatic: r.automatic,
    name: r.name,
    note: r.note,
  );

  // ===================================================================== kayıt

  void _saveContacts() {
    _prefs?.setString(
      _kContacts,
      jsonEncode([for (final c in _contacts.values) c.toJson()]),
    );
  }

  void _saveChats() {
    _prefs?.setString(
      _kChats,
      jsonEncode({
        for (final e in _chats.entries)
          e.key: [for (final m in e.value) m.toJson()],
      }),
    );
  }

  void _saveSos() {
    final s = _mySos;
    if (s == null) {
      _prefs?.remove(_kSos);
    } else {
      _prefs?.setString(_kSos, jsonEncode(s.toJson()));
    }
  }

  // ===================================================================== yardımcılar

  void _setState(MeshConnState s) {
    _state = s;
    _notify();
  }

  void _emitNotice(MeshNotice n) {
    if (!_notices.isClosed) _notices.add(n);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _detach();
    _notices.close();
    super.dispose();
  }
}
