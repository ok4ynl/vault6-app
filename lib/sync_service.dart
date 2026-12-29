import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'state.dart';

enum CloudStatus { connecting, connected, error }

/// Bağlantı durumu + varsa son hata mesajı.
class CloudStatusUpdate {
  const CloudStatusUpdate(this.status, [this.error]);

  final CloudStatus status;
  final String? error;
}

/// Her kullanıcının kendi `users/{eslestirmeKodu}` dokümanını dinler ve
/// yerel değişiklikleri debounce ile geri gönderir.
///
/// Firebase başlatması asla `runApp`'i bloklamaz: arka planda zaman sınırı
/// olmadan çalışır; başarısız olursa bir sonraki yerel değişiklikte yeniden denenir.
class FirestoreSync {
  FirestoreSync._();

  static final FirestoreSync instance = FirestoreSync._();

  static const _collection = 'users';

  /// iOS için açık Firebase yapılandırması: Sideloadly vb. araçlarla
  /// Bundle ID değişse bile Firebase'in doğru projeye bağlanmasını sağlar.
  static const _iosFirebaseOptions = FirebaseOptions(
    apiKey: 'AIzaSyDcQpVbH2MlsVwi0LYl9UaVxJdaNZjlUHE',
    appId: '1:206138456523:ios:d9ecd9a7ed64e394a5de4e',
    messagingSenderId: '206138456523',
    projectId: 'butce-app-d2983',
    storageBucket: 'butce-app-d2983.firebasestorage.app',
  );

  final _changesController = StreamController<void>.broadcast();
  final _statusController = StreamController<CloudStatusUpdate>.broadcast();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  Timer? _pushTimer;
  AppState? _state;
  String? _deviceId;
  String? _pairingCode;
  bool _connecting = false;
  bool _ready = false;
  int _lastRemoteUpdatedAt = 0;
  bool _applyingRemote = false;
  CloudStatus _status = CloudStatus.connecting;
  String? _lastError;

  /// Uzak (Firestore) bir değişiklik uygulandığında yayınlanır; UI bu stream'i dinleyip yenilenir.
  Stream<void> get changes => _changesController.stream;

  /// Bulut bağlantı durumu ve hata mesajı; rozet göstermek için dinlenir.
  Stream<CloudStatusUpdate> get status => _statusController.stream;
  CloudStatusUpdate get statusValue => CloudStatusUpdate(_status, _lastError);

  bool get isReady => _ready;

  /// Bu cihazın kullandığı 6 haneli eşleştirme kodu.
  String? get pairingCode => _pairingCode;

  DocumentReference<Map<String, dynamic>>? get _doc {
    final code = _pairingCode;
    if (code == null || code.isEmpty) return null;
    return FirebaseFirestore.instance.collection(_collection).doc(code);
  }

  /// Hemen döner; eşleştirme kodunu hazırlar ve Firebase bağlantısını arka planda kurar.
  void init(AppState state) {
    if (_state != null || kIsWeb) return;
    _state = state;
    _pairingCode = _resolvePairingCode(state);
    state.onLocalChange = _schedulePush;
    unawaited(_connect());
  }

  String _resolvePairingCode(AppState state) {
    final existing = state.preferences.getString('pairing_code');
    if (existing != null && existing.trim().isNotEmpty) return existing.trim();
    final code = (100000 + Random.secure().nextInt(900000)).toString();
    state.preferences.setString('pairing_code', code);
    return code;
  }

  /// Eşleştirme kodunu değiştirir (saatin telefona bağlanması için) ve
  /// dinleyiciyi yeni `users/{kod}` dokümanına taşır.
  Future<void> setPairingCode(String code) async {
    final normalized = code.trim();
    if (normalized.isEmpty || normalized == _pairingCode) return;
    _pairingCode = normalized;
    await _state?.preferences.setString('pairing_code', normalized);
    _lastRemoteUpdatedAt = 0;
    await _subscription?.cancel();
    _subscription = null;
    if (_ready) _subscribe();
    _schedulePush();
  }

  void _emitStatus(CloudStatus value) {
    _status = value;
    if (!_statusController.isClosed) _statusController.add(CloudStatusUpdate(value, _lastError));
  }

  Future<void> _connect() async {
    if (_connecting || _ready || _state == null) return;
    _connecting = true;
    _emitStatus(CloudStatus.connecting);
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await Firebase.initializeApp(options: _iosFirebaseOptions);
      } else {
        await Firebase.initializeApp();
      }
    } catch (e) {
      // Zaman aşımı veya yapılandırma hatası: uygulama etkilenmez,
      // bir sonraki yerel değişiklikte tekrar denenir.
      _lastError = e.toString();
      _connecting = false;
      _emitStatus(CloudStatus.error);
      return;
    }
    _connecting = false;

    final state = _state!;
    _deviceId = state.preferences.getString('device_id') ??
        List.generate(16, (_) => Random.secure().nextInt(36).toRadixString(36)).join();
    await state.preferences.setString('device_id', _deviceId!);

    _ready = true;
    _subscribe();
    _schedulePush();
  }

  void _subscribe() {
    final doc = _doc;
    final state = _state;
    if (doc == null || state == null) return;
    _subscription = doc.snapshots().listen((snapshot) {
      final data = snapshot.data();
      if (data == null) return;
      _lastError = null;
      _emitStatus(CloudStatus.connected);
      if (_applyingRemote) return;
      final remote = data['data'];
      final deviceId = data['deviceId'];
      final updatedAt = (data['updatedAt'] as num?)?.toInt() ?? 0;
      // Kendi cihazımızın yazdığı güncellemeleri geri uygulamayız.
      if (deviceId == _deviceId) return;
      if (updatedAt <= _lastRemoteUpdatedAt) return;
      if (remote is! Map) return;
      _lastRemoteUpdatedAt = updatedAt;
      _applyingRemote = true;
      state
          .applySnapshot(Map<String, dynamic>.from(remote))
          .whenComplete(() {
        _applyingRemote = false;
        if (!_changesController.isClosed) _changesController.add(null);
      });
    }, onError: (Object e) {
      _lastError = e.toString();
      _emitStatus(CloudStatus.error);
    }, onDone: () {
      _emitStatus(CloudStatus.connecting);
    });
  }

  void _schedulePush() {
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(milliseconds: 500), _pushNow);
  }

  Future<void> _pushNow() async {
    final state = _state;
    final doc = _doc;
    if (state == null || doc == null || kIsWeb) return;
    if (!_ready) {
      // Henüz bağlanamadıysak bu değişiklikle yeniden dene.
      unawaited(_connect());
      return;
    }
    try {
      await doc.set({
        'data': state.snapshotJson(),
        'deviceId': _deviceId,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
    } catch (e) {
      _lastError = e.toString();
      _emitStatus(CloudStatus.error);
      // Çevrimdışı veya izin hatasında yerel kayıt etkilenmez; sonraki değişiklikte tekrar denenir.
    }
  }

  Future<void> dispose() async {
    _pushTimer?.cancel();
    await _subscription?.cancel();
    _state?.onLocalChange = null;
    await _changesController.close();
    await _statusController.close();
  }
}
