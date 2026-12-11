import 'package:audioplayers/audioplayers.dart';

enum SoundEffect {
  whistle,
  kickPass,
  kickShot,
  postHit,
  save,
  goalRoar,
}

/// Lightweight sound playback interface decoupled from engine and testable headless.
abstract class SoundService {
  bool get enabled;
  set enabled(bool value);

  Future<void> play(SoundEffect effect);
  void dispose();
}

class NoopSoundService implements SoundService {
  @override
  bool enabled = false;

  @override
  Future<void> play(SoundEffect effect) async {}

  @override
  void dispose() {}
}

class AudioPlayersSoundService implements SoundService {
  final AudioPlayer _sfxPlayer = AudioPlayer();
  final AudioPlayer _crowdPlayer = AudioPlayer();

  @override
  bool enabled = true;

  static const Map<SoundEffect, String> _assetPaths = {
    SoundEffect.whistle: 'audio/whistle.wav',
    SoundEffect.kickPass: 'audio/kick_pass.wav',
    SoundEffect.kickShot: 'audio/kick_shot.wav',
    SoundEffect.postHit: 'audio/post_hit.wav',
    SoundEffect.save: 'audio/save.wav',
    SoundEffect.goalRoar: 'audio/goal_roar.wav',
  };

  @override
  Future<void> play(SoundEffect effect) async {
    if (!enabled) return;
    final path = _assetPaths[effect];
    if (path == null) return;

    try {
      final player = effect == SoundEffect.goalRoar ? _crowdPlayer : _sfxPlayer;
      await player.stop();
      await player.play(AssetSource(path), volume: effect == SoundEffect.goalRoar ? 0.75 : 0.65);
    } catch (_) {
      // Ignore autoplay blocks or missing audio hardware cleanly
    }
  }

  @override
  void dispose() {
    _sfxPlayer.dispose();
    _crowdPlayer.dispose();
  }
}
