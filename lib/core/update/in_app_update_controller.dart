import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_update/in_app_update.dart';

import 'update_policy.dart';

/// Play のアプリ内アップデート（フレキシブル）への窓口。テストで差し替える。
abstract class UpdateGateway {
  Future<AppUpdateInfo> check();
  Future<AppUpdateResult> startFlexible();
  Future<void> complete();
  Stream<InstallStatus> get statuses;
}

class PlayUpdateGateway implements UpdateGateway {
  const PlayUpdateGateway();

  @override
  Future<AppUpdateInfo> check() => InAppUpdate.checkForUpdate();

  @override
  Future<AppUpdateResult> startFlexible() => InAppUpdate.startFlexibleUpdate();

  @override
  Future<void> complete() => InAppUpdate.completeFlexibleUpdate();

  @override
  Stream<InstallStatus> get statuses => InAppUpdate.installUpdateListener;
}

/// どの版を、いつ勧めたかの記録。
abstract class UpdateAskStore {
  Future<({int? versionCode, DateTime? at})> read();
  Future<void> write(int versionCode, DateTime at);
}

class SecureUpdateAskStore implements UpdateAskStore {
  SecureUpdateAskStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;
  static const _keyCode = 'update_asked_version_code';
  static const _keyAt = 'update_asked_at';

  @override
  Future<({int? versionCode, DateTime? at})> read() async {
    final code = int.tryParse(await _storage.read(key: _keyCode) ?? '');
    final atMs = int.tryParse(await _storage.read(key: _keyAt) ?? '');
    return (
      versionCode: code,
      at: atMs == null ? null : DateTime.fromMillisecondsSinceEpoch(atMs),
    );
  }

  @override
  Future<void> write(int versionCode, DateTime at) async {
    await _storage.write(key: _keyCode, value: '$versionCode');
    await _storage.write(key: _keyAt, value: '${at.millisecondsSinceEpoch}');
  }
}

/// 起動時に Play に新しい版を聞き、あれば Play の確認画面を出す。
/// 裏でのダウンロードが終わったら [ready] が true になり、画面の下に
/// 「再起動して更新」の帯を出す。
///
/// 開発版・手元ビルドでは Play が「持っていない」と返すので何も起きない。
/// 失敗はすべて黙って無視する（更新を勧められないだけで、アプリは使える）。
class InAppUpdateController extends ChangeNotifier {
  InAppUpdateController({
    UpdateGateway? gateway,
    UpdateAskStore? store,
    UpdatePolicy policy = const UpdatePolicy(),
    bool? enabled,
    DateTime Function()? clock,
  })  : _gateway = gateway ?? const PlayUpdateGateway(),
        _store = store ?? SecureUpdateAskStore(),
        _policy = policy,
        _enabled = enabled ?? (!kDebugMode && Platform.isAndroid),
        _clock = clock ?? DateTime.now;

  final UpdateGateway _gateway;
  final UpdateAskStore _store;
  final UpdatePolicy _policy;
  final bool _enabled;
  final DateTime Function() _clock;

  StreamSubscription<InstallStatus>? _sub;
  bool _started = false;
  bool _disposed = false;
  bool _ready = false;
  bool _dismissed = false;

  /// ダウンロードが進んでいるかもしれない（このときだけ、戻るたびに聞き直す。
  /// プラグインは聞くたびにリスナーを足すので、むやみに聞かない）。
  bool _downloadMayBePending = false;

  /// ダウンロードが終わり、再起動すれば新しい版になる。
  bool get ready => _ready;

  /// 帯を出すか（「あとで」を押したら、次に起動するまで出さない）。
  bool get showBar => _ready && !_dismissed;

  /// 起動時に一度だけ呼ぶ。
  Future<void> start() async {
    if (!_enabled || _started) return;
    _started = true;
    try {
      _sub = _gateway.statuses.listen(
        (s) {
          if (s == InstallStatus.downloaded) _markReady();
        },
        onError: (Object _) {},
      );
      final info = await _gateway.check();
      if (_disposed) return;
      if (info.installStatus == InstallStatus.downloaded) {
        _markReady();
        return;
      }
      if (info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress) {
        _downloadMayBePending = true;
        return;
      }
      final code = info.availableVersionCode;
      if (info.updateAvailability != UpdateAvailability.updateAvailable ||
          !info.flexibleUpdateAllowed ||
          code == null) {
        return;
      }
      final last = await _store.read();
      final now = _clock();
      if (!_policy.shouldAsk(
        availableVersionCode: code,
        lastAskedVersionCode: last.versionCode,
        lastAskedAt: last.at,
        now: now,
      )) {
        return;
      }
      // 確認画面を出せたとき（受けた・断った）だけ「勧めた」と記録する。
      // 受けた場合、この Future はダウンロードが終わったときに返る。
      _downloadMayBePending = true;
      final result = await _gateway.startFlexible();
      if (result != AppUpdateResult.inAppUpdateFailed) {
        await _store.write(code, now);
      }
      if (result == AppUpdateResult.success) {
        _markReady();
      } else {
        _downloadMayBePending = false;
      }
    } catch (_) {
      // Play が無い端末・Play 以外から入れた版・通信の失敗など。
    }
  }

  /// アプリに戻ったとき、裏で終わっていたダウンロードを拾う。
  Future<void> recheckDownloaded() async {
    if (!_enabled || _ready || !_downloadMayBePending) return;
    try {
      final info = await _gateway.check();
      if (info.installStatus == InstallStatus.downloaded) _markReady();
    } catch (_) {}
  }

  /// 「あとで」。次に起動するまで帯を隠す。
  void later() {
    _dismissed = true;
    _notify();
  }

  /// 「再起動して更新」。Play が入れ替えてアプリを起動し直す。
  Future<void> restart() async {
    try {
      await _gateway.complete();
    } catch (_) {}
  }

  void _markReady() {
    if (_ready) return;
    _ready = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}

final inAppUpdateProvider = ChangeNotifierProvider<InAppUpdateController>(
  (ref) => InAppUpdateController(),
);
