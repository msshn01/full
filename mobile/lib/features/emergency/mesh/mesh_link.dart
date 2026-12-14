import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'mesh_protocol.dart';

/// Taramada görülen bir kart (reklamdaki üretici verisinden).
class CardAd {
  const CardAd({
    required this.id,
    required this.name,
    required this.role,
    required this.acil,
    required this.rssi,
    this.handle,
  });

  /// 6 baytlık kart kimliği, 12 büyük harf hex (ör. F024F99182C0).
  final String id;
  final String name;
  final CardRole? role;
  final bool acil;
  final int rssi;

  /// Gerçek bağlantı için cihaz nesnesi (sahte kartta null).
  final Object? handle;

  /// Üretici verisini çözer: `'A' 'M' 01 <rol> <mod> <kart 6 bayt>`. İmza yoksa null.
  static CardAd? fromManufacturerData(
    List<int> data, {
    required String name,
    required int rssi,
    Object? handle,
  }) {
    if (data.length < 11 ||
        data[0] != 0x41 ||
        data[1] != 0x4D ||
        data[2] != 0x01) {
      return null;
    }
    final id = data
        .sublist(5, 11)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    return CardAd(
      id: id,
      name: name.isEmpty ? 'Kart ${id.substring(8)}' : name,
      role: CardRole.fromByte(data[3]),
      acil: data[4] == 1,
      rssi: rssi,
      handle: handle,
    );
  }
}

enum MeshPermission {
  granted,
  denied,
  permanentlyDenied,
  bluetoothOff,
  unsupported,
}

/// Kartla konuşan katman. Gerçek Bluetooth ([BleMeshLink]) ve sahte kart ([FakeMeshLink]) aynı arayüzü uygular.
abstract class MeshLink {
  /// Karttan gelen tam satırlar (`\n` ile bölünmüş, `\r` atılmış).
  Stream<String> get lines;

  /// Bağlantı açık mı. Beklenmedik kopmada false olur.
  ValueListenable<bool> get connected;

  bool get isFake;

  Future<MeshPermission> ensureReady();
  Future<List<CardAd>> scan({Duration timeout = const Duration(seconds: 4)});
  Future<void> connect(CardAd card);
  Future<void> disconnect();

  /// Bir satır gönderir (sonuna `\n` eklenir). Gönderimler sıralıdır.
  Future<void> sendLine(String line);

  Future<void> openSettings();
  void dispose();
}

/// Gelen baytları satırlara böler (kartın cevabı birden fazla bildirime bölünebilir).
class MeshLineBuffer {
  final _buf = <int>[];

  Iterable<String> add(List<int> bytes) sync* {
    for (final b in bytes) {
      if (b == 0x0A) {
        final line = utf8
            .decode(_buf, allowMalformed: true)
            .replaceAll('\r', '');
        _buf.clear();
        if (line.isNotEmpty) yield line;
      } else {
        _buf.add(b);
        if (_buf.length > 1024) _buf.clear(); // bozuk akış: tamponu taşırma
      }
    }
  }

  void clear() => _buf.clear();
}

/// Gerçek kart: Bluetooth Low Energy + Nordic UART Service.
class BleMeshLink implements MeshLink {
  final _lines = StreamController<String>.broadcast();
  final _connected = ValueNotifier<bool>(false);
  final _splitter = MeshLineBuffer();

  BluetoothDevice? _device;
  BluetoothCharacteristic? _rx;
  StreamSubscription<List<int>>? _txSub;
  StreamSubscription<BluetoothConnectionState>? _stateSub;
  Future<void> _queue = Future.value();

  @override
  Stream<String> get lines => _lines.stream;

  @override
  ValueListenable<bool> get connected => _connected;

  @override
  bool get isFake => false;

  @override
  Future<MeshPermission> ensureReady() async {
    try {
      if (!await FlutterBluePlus.isSupported) return MeshPermission.unsupported;
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
      final scan = statuses[Permission.bluetoothScan];
      final conn = statuses[Permission.bluetoothConnect];
      // Android 11 ve altında (ve 12+'da neverForLocation olmadan) BLE taraması konum izni ister;
      // izin yoksa tarama hata vermeden boş döner. Bu yüzden konum da şart.
      final loc = statuses[Permission.locationWhenInUse];
      bool bad(PermissionStatus? s) =>
          s != null && (s.isDenied || s.isPermanentlyDenied);
      if ((scan?.isPermanentlyDenied ?? false) ||
          (conn?.isPermanentlyDenied ?? false) ||
          (loc?.isPermanentlyDenied ?? false)) {
        return MeshPermission.permanentlyDenied;
      }
      if (bad(scan) || bad(conn) || bad(loc)) return MeshPermission.denied;

      var state = await FlutterBluePlus.adapterState
          .where((s) => s != BluetoothAdapterState.unknown)
          .first
          .timeout(
            const Duration(seconds: 3),
            onTimeout: () => FlutterBluePlus.adapterStateNow,
          );
      if (state != BluetoothAdapterState.on) {
        try {
          await FlutterBluePlus.turnOn(timeout: 15);
          state = BluetoothAdapterState.on;
        } catch (_) {
          return MeshPermission.bluetoothOff;
        }
      }
      return MeshPermission.granted;
    } catch (e) {
      debugPrint('mesh: izin/adaptör hatası: $e');
      return MeshPermission.unsupported;
    }
  }

  @override
  Future<List<CardAd>> scan({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final found = <String, CardAd>{};
    // onScanResults: önceki taramanın sonuçlarını tekrar göndermez (scanResults gönderir ve
    // artık yakında olmayan bir kart eski RSSI'siyle "en güçlü" seçilebilir).
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        final data = r.advertisementData.manufacturerData[meshManufacturerId];
        if (data == null) continue;
        final ad = CardAd.fromManufacturerData(
          data,
          name: r.advertisementData.advName.isNotEmpty
              ? r.advertisementData.advName
              : r.device.advName,
          rssi: r.rssi,
          handle: r.device,
        );
        if (ad != null) found[ad.id] = ad;
      }
    });
    try {
      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidScanMode: AndroidScanMode.lowLatency,
      );
      await FlutterBluePlus.isScanning
          .where((s) => !s)
          .first
          .timeout(
            timeout + const Duration(seconds: 2),
            onTimeout: () => false,
          );
    } finally {
      await sub.cancel();
      if (FlutterBluePlus.isScanningNow) await FlutterBluePlus.stopScan();
    }
    final list = found.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  @override
  Future<void> connect(CardAd card) async {
    await disconnect();
    final device = card.handle is BluetoothDevice
        ? card.handle! as BluetoothDevice
        : throw StateError('Kart cihazı yok');
    _device = device;
    try {
      await _open(device);
    } catch (_) {
      // Yarım kalan bağlantı kartın 4 telefonluk yerinden birini boşa tutmasın.
      await disconnect();
      rethrow;
    }
  }

  Future<void> _open(BluetoothDevice device) async {
    await device.connect(
      license: License.nonprofit,
      timeout: const Duration(seconds: 12),
      mtu: 247,
    );
    final services = await device.discoverServices();
    final service = services.firstWhere(
      (s) => s.uuid.str128.toLowerCase() == MeshUuids.service,
      orElse: () => throw StateError('Kartta mesaj servisi yok'),
    );
    BluetoothCharacteristic? rx;
    BluetoothCharacteristic? tx;
    for (final c in service.characteristics) {
      final u = c.uuid.str128.toLowerCase();
      if (u == MeshUuids.rx) rx = c;
      if (u == MeshUuids.tx) tx = c;
    }
    if (rx == null || tx == null) {
      throw StateError('Kartın mesaj kanalları bulunamadı');
    }
    _rx = rx;
    _splitter.clear();
    _txSub = tx.onValueReceived.listen((bytes) {
      for (final line in _splitter.add(bytes)) {
        _lines.add(line);
      }
    });
    device.cancelWhenDisconnected(_txSub!);
    await tx.setNotifyValue(true);
    _stateSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) {
        _connected.value = false;
        _rx = null;
      }
    });
    _connected.value = true;
  }

  @override
  Future<void> disconnect() async {
    _connected.value = false;
    await _stateSub?.cancel();
    _stateSub = null;
    await _txSub?.cancel();
    _txSub = null;
    _rx = null;
    final d = _device;
    _device = null;
    if (d != null) {
      try {
        await d.disconnect();
      } catch (_) {}
    }
  }

  @override
  Future<void> sendLine(String line) {
    final next = _queue.then((_) => _write(line));
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> _write(String line) async {
    final rx = _rx;
    final device = _device;
    if (rx == null || device == null || !_connected.value) {
      throw StateError('Karta bağlı değil');
    }
    final bytes = utf8.encode('$line\n');
    final chunk = (device.mtuNow - 3).clamp(20, 244);
    final noResp = rx.properties.writeWithoutResponse;
    for (var i = 0; i < bytes.length; i += chunk) {
      final end = (i + chunk) > bytes.length ? bytes.length : i + chunk;
      await rx.write(
        bytes.sublist(i, end),
        withoutResponse: noResp && !rx.properties.write,
      );
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }

  @override
  void dispose() {
    unawaited(disconnect());
    _lines.close();
  }
}
