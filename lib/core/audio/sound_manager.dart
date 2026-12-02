import 'dart:developer' as developer;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum SoundId {
  theta('snd_01_theta.ogg'),
  ambient('snd_02_ambient.ogg'),
  bowlStrike('snd_03_bowl_strike.ogg'),
  breath('snd_04_breath.ogg'),
  bowlSustain('snd_05_bowl_sustain.ogg'),
  ambientLoop('snd_06_ambient_loop.ogg'),
  click('snd_07_click.aac'),
  drop('snd_08_drop.aac'),
  breathe('snd_09_breathe.ogg');

  final String fileName;
  const SoundId(this.fileName);
}

class SoundManager {
  /// [playerFactory] はテスト用（本物の AudioPlayer の代わりを差し込む）。
  SoundManager({AudioPlayer Function()? playerFactory})
      : _playerFactory = playerFactory ?? AudioPlayer.new;

  final AudioPlayer Function() _playerFactory;
  final Map<SoundId, AudioPlayer> _players = {};
  bool _enabled = true;
  bool _disposed = false;

  /// 音ごとの「世代」。play / stop のたびに進め、準備中（await 中）に stop が来たら
  /// 遅れて始まる再生を取り消すために使う。
  final Map<SoundId, int> _generation = {};

  int _bump(SoundId sound) => _generation[sound] = (_generation[sound] ?? 0) + 1;

  /// いま鳴らしている「ループ再生」の音（環境音など）。別の経路で止まったときも表示を合わせられるよう通知する。
  final ValueNotifier<Set<SoundId>> looping = ValueNotifier<Set<SoundId>>(const {});

  void _setLooping(SoundId sound, bool on) {
    if (_disposed) return;
    final next = {...looping.value};
    if (on ? next.add(sound) : next.remove(sound)) looping.value = next;
  }

  bool get enabled => _enabled;
  set enabled(bool value) => _enabled = value;

  Future<void> play(SoundId sound, {bool loop = false}) async {
    if (!_enabled) return;

    try {
      final gen = _bump(sound);
      final player = _players[sound] ?? _playerFactory();
      _players[sound] = player;

      if (loop) {
        await player.setReleaseMode(ReleaseMode.loop);
      } else {
        await player.setReleaseMode(ReleaseMode.release);
      }
      // 準備中に stop / 別の play / dispose が来ていたら、この再生は始めない。
      if (_disposed || gen != _generation[sound]) return;

      if (loop) _setLooping(sound, true);
      await player.play(AssetSource('sounds/${sound.fileName}'));
      // 再生開始の待ち中に stop が来ていたら、いま始まった音を止める（鳴り続け防止）。
      if (_disposed || gen != _generation[sound]) {
        await player.stop();
      }
    } catch (e) {
      if (!_disposed) _setLooping(sound, false);
      developer.log(
        'Failed to play sound: ${sound.fileName}',
        name: 'SoundManager',
        error: e,
      );
    }
  }

  Future<void> stop(SoundId sound) async {
    _bump(sound);
    _setLooping(sound, false);
    try {
      await _players[sound]?.stop();
    } catch (e) {
      developer.log(
        'Failed to stop sound: ${sound.fileName}',
        name: 'SoundManager',
        error: e,
      );
    }
  }

  Future<void> stopAll() async {
    for (final sound in _players.keys.toList()) {
      _bump(sound);
    }
    if (looping.value.isNotEmpty) looping.value = const {};
    for (final player in _players.values) {
      try {
        await player.stop();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final player in _players.values) {
      await player.dispose();
    }
    _players.clear();
    _generation.clear();
    looping.dispose();
  }
}
