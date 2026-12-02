import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/core/audio/sound_manager.dart';

/// play() の await を手動で進められる偽プレーヤー。
class _FakePlayer implements AudioPlayer {
  final Completer<void> releaseGate = Completer<void>();
  final Completer<void> playGate = Completer<void>();
  bool gateRelease = false;
  bool gatePlay = false;
  bool playing = false;
  int playCalls = 0;
  int stopCalls = 0;
  bool disposed = false;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {
    if (gateRelease) await releaseGate.future;
  }

  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    playCalls++;
    if (gatePlay) await playGate.future;
    playing = true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    playing = false;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('準備中（setReleaseMode の await 中）に stop が来たら再生を始めない', () async {
    final p = _FakePlayer()..gateRelease = true;
    final m = SoundManager(playerFactory: () => p);
    final f = m.play(SoundId.ambientLoop, loop: true);
    await m.stop(SoundId.ambientLoop);
    p.releaseGate.complete();
    await f;
    expect(p.playCalls, 0);
    expect(p.playing, isFalse);
    expect(m.looping.value, isEmpty);
  });

  test('再生開始の待ち中に stop が来たら、始まった音を止める', () async {
    final p = _FakePlayer()..gatePlay = true;
    final m = SoundManager(playerFactory: () => p);
    final f = m.play(SoundId.ambientLoop, loop: true);
    await Future<void>.delayed(Duration.zero);
    expect(m.looping.value, contains(SoundId.ambientLoop));
    await m.stop(SoundId.ambientLoop);
    p.playGate.complete();
    await f;
    expect(p.playing, isFalse);
    expect(m.looping.value, isEmpty);
  });

  test('stopAll でも準備中の再生は取り消される', () async {
    final p = _FakePlayer()..gateRelease = true;
    final m = SoundManager(playerFactory: () => p);
    final f = m.play(SoundId.ambientLoop, loop: true);
    await m.stopAll();
    p.releaseGate.complete();
    await f;
    expect(p.playCalls, 0);
  });

  test('stop が無ければ通常どおり鳴る', () async {
    final p = _FakePlayer();
    final m = SoundManager(playerFactory: () => p);
    await m.play(SoundId.ambientLoop, loop: true);
    expect(p.playing, isTrue);
    expect(m.looping.value, contains(SoundId.ambientLoop));
  });

  test('dispose は looping を破棄し、以降の play は何もしない', () async {
    final p = _FakePlayer();
    final m = SoundManager(playerFactory: () => p);
    await m.play(SoundId.ambientLoop, loop: true);
    await m.dispose();
    expect(p.disposed, isTrue);
    await m.play(SoundId.ambientLoop, loop: true); // 例外にならない
    await m.stop(SoundId.ambientLoop);
    await m.dispose(); // 二重 dispose も安全
    expect(() => m.looping.addListener(() {}), throwsFlutterError);
  });
}
