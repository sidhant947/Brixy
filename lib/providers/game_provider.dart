import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/game_models.dart';
import '../services/block_engine.dart';
import '../services/haptics.dart';
import '../services/level_generator.dart';
import '../services/levels.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import 'theme_provider.dart';

class AppStateScope extends InheritedWidget {
  final ThemeNotifier themeNotifier;
  final GameNotifier gameNotifier;

  const AppStateScope({
    super.key,
    required this.themeNotifier,
    required this.gameNotifier,
    required super.child,
  });

  static AppStateScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppStateScope oldWidget) => false;
}

class GameNotifier extends ChangeNotifier {
  GameState _state;
  int _highestLevel;
  bool _isRandom = false;
  PuzzleDifficulty? _difficulty;
  int? _timeRemainingSeconds;
  Timer? _timer;

  GameNotifier()
      : _highestLevel = StorageService.getHighestLevel(),
        _state = GameState.initial(
          _resolveLevel(StorageService.getHighestLevel()),
        ) {
    _startTimerIfNeeded();
  }

  static LevelDef _resolveLevel(int levelNumber) {
    if (levelNumber >= 1 && levelNumber <= gameLevels.length) {
      return gameLevels[levelNumber - 1];
    }
    return LevelGenerator.generate(levelNumber);
  }

  GameState get state => _state;
  int get highestLevel => _highestLevel;
  bool get isRandom => _isRandom;
  PuzzleDifficulty? get difficulty => _difficulty;
  int? get timeRemainingSeconds => _timeRemainingSeconds;

  void _startTimerIfNeeded() {
    _timer?.cancel();
    _timer = null;
    final limit = StorageService.getTimerEnabled()
        ? _state.level.timeLimitSeconds
        : null;
    if (limit == null) {
      _timeRemainingSeconds = null;
      return;
    }
    _timeRemainingSeconds = limit;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_state.isWon || _state.isLost) {
        _timer?.cancel();
        return;
      }
      final rem = (_timeRemainingSeconds ?? 0) - 1;
      if (rem <= 0) {
        _timer?.cancel();
        Haptics.heavy();
        SoundService.lose();
        _timeRemainingSeconds = 0;
        _state = _state.withTimedOut();
      } else {
        _timeRemainingSeconds = rem;
        if (rem <= 10) {
          Haptics.light();
        }
      }
      notifyListeners();
    });
  }

  void startLevel(int level) {
    _isRandom = false;
    _difficulty = null;
    _state = GameState.initial(_resolveLevel(level));
    _startTimerIfNeeded();
    notifyListeners();
  }

  void startRandomPuzzle(PuzzleDifficulty difficulty, {int? seed}) {
    final rng = Random(seed);
    final span = difficulty.maxLevel - difficulty.minLevel + 1;
    final picked = difficulty.minLevel + rng.nextInt(span);
    _isRandom = true;
    _difficulty = difficulty;
    _state = GameState.initial(LevelGenerator.generate(picked));
    _startTimerIfNeeded();
    notifyListeners();
  }

  void restartCurrentLevel() {
    _state = GameState.initial(_state.level);
    _startTimerIfNeeded();
    notifyListeners();
  }

  void nextLevel() {
    if (_isRandom && _difficulty != null) {
      startRandomPuzzle(_difficulty!);
      return;
    }
    startLevel(_state.level.levelNumber + 1);
  }

  void onMove(MoveResult result) {
    _state = result.state;
    if (_state.isWon) {
      _timer?.cancel();
      if (!_isRandom) {
        final nextLvl = _state.level.levelNumber + 1;
        StorageService.setHighestLevel(nextLvl);
        if (nextLvl > _highestLevel) {
          _highestLevel = nextLvl;
        }
      }
      Haptics.heavy();
      SoundService.win();
    } else if (_state.isLost) {
      _timer?.cancel();
      Haptics.heavy();
      SoundService.lose();
    } else if (result.exited) {
      Haptics.medium();
      SoundService.exit();
      if (result.unlockedBlockIds.isNotEmpty) {
        SoundService.thaw();
      }
    } else {
      Haptics.light();
      SoundService.slide();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
