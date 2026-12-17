import 'package:audioplayers/audioplayers.dart';
import 'storage_service.dart';

enum _SoundEffect {
  slide('sounds/slide.wav', 3),
  exit('sounds/exit.wav', 3),
  win('sounds/win.wav', 1),
  lose('sounds/lose.wav', 1),
  bump('sounds/bump.wav', 1),
  thaw('sounds/thaw.wav', 1);

  const _SoundEffect(this.assetPath, this.poolSize);

  final String assetPath;
  final int poolSize;
}

abstract final class SoundService {
  static final Map<_SoundEffect, List<AudioPlayer>> _pools = {};
  static final Map<_SoundEffect, int> _indices = {};
  static Future<void>? _configuring;
  static int _sessionToken = 0;

  static DateTime? _lastExitAt;
  static int _exitCombo = 1;

  static int get debugPlayerCount =>
      _pools.values.fold(0, (sum, list) => sum + list.length);

  static AudioContext get _audioContext => AudioContextConfig(
        focus: AudioContextConfigFocus.mixWithOthers,
      ).build();

  static void slide() => _play(_SoundEffect.slide);
  static void exit() => _play(_SoundEffect.exit);
  static void win() => _play(_SoundEffect.win);
  static void lose() => _play(_SoundEffect.lose);
  static void bump() => _play(_SoundEffect.bump);
  static void thaw() => _play(_SoundEffect.thaw);

  static Future<AudioPlayer?> _createConfiguredPlayer(Source source) async {
    final player = AudioPlayer();
    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setAudioContext(_audioContext);
      await player.setSource(source);
      return player;
    } catch (_) {
      try {
        await player.dispose();
      } catch (_) {}
      return null;
    }
  }

  static Future<void> _ensureConfigured() {
    return _configuring ??= _configure().catchError((_) {
      _configuring = null;
    });
  }

  static Future<void> _configure() async {
    final session = _sessionToken;
    final created = <_SoundEffect, List<AudioPlayer>>{};
    for (final effect in _SoundEffect.values) {
      final source = AssetSource(effect.assetPath);
      final list = <AudioPlayer>[];
      for (var i = 0; i < effect.poolSize; i++) {
        if (session != _sessionToken) {
          await _disposePlayers([
            ...created.values.expand((e) => e),
            ...list,
          ]);
          return;
        }
        final player = await _createConfiguredPlayer(source);
        if (player != null) {
          list.add(player);
        }
      }
      if (list.isNotEmpty) {
        created[effect] = list;
      }
    }
    if (session != _sessionToken) {
      await _disposePlayers(created.values.expand((e) => e));
      return;
    }
    _pools.addAll(created);
  }

  static Future<void> _disposePlayers(Iterable<AudioPlayer> players) async {
    for (final player in players) {
      try {
        await player.dispose();
      } catch (_) {}
    }
  }

  static Future<void> _play(_SoundEffect effect) async {
    if (!StorageService.getSoundEnabled()) return;
    final session = _sessionToken;
    try {
      await _ensureConfigured();
      if (session != _sessionToken) return;
      final players = _pools[effect];
      if (players == null || players.isEmpty) return;
      final nextIndex = ((_indices[effect] ?? -1) + 1) % players.length;
      _indices[effect] = nextIndex;
      final player = players[nextIndex];
      await player.stop();
      if (session != _sessionToken) return;
      if (effect == _SoundEffect.exit) {
        final now = DateTime.now();
        _exitCombo = (_lastExitAt != null &&
                now.difference(_lastExitAt!).inMilliseconds < 2500)
            ? (_exitCombo + 1).clamp(1, 7)
            : 1;
        _lastExitAt = now;
        try {
          await player.setPlaybackRate(1.0 + (_exitCombo - 1) * 0.06);
        } catch (_) {}
      }
      await player.resume();
    } catch (_) {}
  }

  static Future<void> dispose() async {
    _sessionToken++;
    _configuring = null;
    _indices.clear();
    _lastExitAt = null;
    _exitCombo = 1;
    final players = _pools.values.expand((e) => e).toList();
    _pools.clear();
    await _disposePlayers(players);
  }
}
