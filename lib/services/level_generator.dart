import 'dart:math';
import '../models/game_models.dart';
import 'levels.dart';

class DifficultyProfile {
  const DifficultyProfile({
    required this.levelNumber,
    required this.effectiveLevel,
    required this.isHard,
    required this.gridSize,
    required this.targetDensity,
    required this.allowComplexShapes,
    required this.allowDirectional,
    required this.allowFrozen,
    required this.allowMultiLayer,
    required this.timeLimitSeconds,
  });

  factory DifficultyProfile.forLevel(int levelNumber) {
    final effective = levelNumber.clamp(1, 1000);
    final cyclePos = (effective - 1) % 5;
    final isHard = cyclePos == 4;

    final int gridSize;
    if (effective <= 10) {
      gridSize = 4;
    } else if (effective <= 40) {
      gridSize = 5;
    } else if (effective <= 120) {
      gridSize = 6;
    } else if (effective <= 300) {
      gridSize = 7;
    } else if (effective < 500) {
      gridSize = 8;
    } else if (effective < 750) {
      gridSize = 9;
    } else {
      gridSize = 10;
    }

    const targetDensity = 1.0;

    final int? timeLimitSeconds = effective >= 3
        ? (10 +
              gridSize * gridSize * 2 +
              (gridSize > 7 ? (gridSize - 7) * 45 : 0) +
              (isHard ? 15 : 0))
        : null;

    return DifficultyProfile(
      levelNumber: levelNumber,
      effectiveLevel: effective,
      isHard: isHard,
      gridSize: gridSize,
      targetDensity: targetDensity,
      allowComplexShapes: false,
      allowDirectional: effective >= 5,
      allowFrozen: effective >= 6,
      allowMultiLayer: effective >= 7,
      timeLimitSeconds: timeLimitSeconds,
    );
  }

  final int levelNumber;
  final int effectiveLevel;
  final bool isHard;
  final int gridSize;
  final double targetDensity;
  final bool allowComplexShapes;
  final bool allowDirectional;
  final bool allowFrozen;
  final bool allowMultiLayer;
  final int? timeLimitSeconds;
}

class LevelGenerator {
  static const _cell1x1 = [GridPos(0, 0)];

  static LevelDef generate(int levelNumber) {
    if (levelNumber >= 1 && levelNumber <= gameLevels.length) {
      return gameLevels[levelNumber - 1];
    }

    final profile = DifficultyProfile.forLevel(levelNumber);
    final seed = levelNumber * 0x9E3779B9;
    final rng = Random(seed);
    final level = _build1x1Level(levelNumber, profile, rng);
    if (level != null) {
      return LevelDef(
        levelNumber: levelNumber,
        rows: level.rows,
        cols: level.cols,
        exits: level.exits,
        blocks: level.blocks,
        maxMoves: null,
        timeLimitSeconds: profile.timeLimitSeconds,
      );
    }

    final fallback = gameLevels.last;
    return LevelDef(
      levelNumber: levelNumber,
      rows: fallback.rows,
      cols: fallback.cols,
      exits: fallback.exits,
      blocks: fallback.blocks,
      maxMoves: null,
      timeLimitSeconds: profile.timeLimitSeconds,
    );
  }

  static LevelDef? _build1x1Level(
    int levelNumber,
    DifficultyProfile profile,
    Random rng,
  ) {
    final size = profile.gridSize;
    final palette = List<BlockColor>.from(BlockColor.values)..shuffle(rng);
    final colorCount = min(palette.length, max(3, min(5, size - 1)));
    final colors = palette.sublist(0, colorCount);

    final exits = _buildDistinctExits(size, colors, rng);
    if (exits.isEmpty) return null;

    final exitColors = exits.map((e) => e.color).toList();
    final blocks = <BlockState>[];
    var idx = 0;

    final gateCells = <GridPos, BlockColor>{};
    for (final g in exits) {
      for (var k = g.start; k < g.start + g.length; k++) {
        final pos = switch (g.side) {
          ExitSide.top => GridPos(0, k),
          ExitSide.bottom => GridPos(size - 1, k),
          ExitSide.left => GridPos(k, 0),
          ExitSide.right => GridPos(k, size - 1),
        };
        gateCells[pos] = g.color;
      }
    }

    final openPositions = gateCells.keys.toList()..shuffle(rng);
    final allowedTurn1 = openPositions.take(1).toSet();

    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final pos = GridPos(r, c);
        final directGateColor = gateCells[pos];

        final BlockColor color;
        if (directGateColor != null && allowedTurn1.contains(pos)) {
          color = directGateColor;
        } else if (directGateColor != null) {
          final others =
              exitColors.where((col) => col != directGateColor).toList();
          color = others.isNotEmpty
              ? others[rng.nextInt(others.length)]
              : exitColors[rng.nextInt(exitColors.length)];
        } else {
          color = exitColors[rng.nextInt(exitColors.length)];
        }

        final isCentralCore = size >= 7 &&
            r >= 2 &&
            r <= size - 3 &&
            c >= 2 &&
            c <= size - 3;

        BlockColor? innerColor;
        final multiChance = isCentralCore
            ? (profile.isHard ? 0.65 : 0.45)
            : (profile.isHard ? 0.22 : 0.12);
        if (profile.allowMultiLayer &&
            !allowedTurn1.contains(pos) &&
            rng.nextDouble() < multiChance) {
          final others = exitColors.where((col) => col != color).toList();
          if (others.isNotEmpty) {
            innerColor = others[rng.nextInt(others.length)];
          }
        }

        var axis = BlockAxis.both;
        final dirChance = isCentralCore
            ? (profile.isHard ? 0.7 : 0.5)
            : (profile.isHard ? 0.25 : 0.15);
        if (profile.allowDirectional &&
            innerColor == null &&
            !allowedTurn1.contains(pos) &&
            rng.nextDouble() < dirChance) {
          final canH = exits.any((g) =>
              g.color == color &&
              (g.side == ExitSide.left || g.side == ExitSide.right) &&
              r >= g.start &&
              r < g.start + g.length);
          final canV = exits.any((g) =>
              g.color == color &&
              (g.side == ExitSide.top || g.side == ExitSide.bottom) &&
              c >= g.start &&
              c < g.start + g.length);
          if (canH && !canV) {
            axis = BlockAxis.horizontal;
          } else if (canV && !canH) {
            axis = BlockAxis.vertical;
          }
        }

        var freezeRemaining = 0;
        final isInterior =
            r > 0 && r < size - 1 && c > 0 && c < size - 1;
        if (isCentralCore) {
          final layer = min(min(r, size - 1 - r), min(c, size - 1 - c));
          final depth = layer - 2;
          freezeRemaining =
              4 + depth * 8 + depth * depth * 4 + (profile.isHard ? 2 : 0);
        } else if (profile.allowFrozen &&
            isInterior &&
            rng.nextDouble() < (profile.isHard ? 0.25 : 0.15)) {
          freezeRemaining = profile.isHard ? 3 : 2;
        }

        blocks.add(
          BlockState(
            id: 'b${idx++}',
            cells: _cell1x1,
            row: r,
            col: c,
            color: color,
            innerColor: innerColor,
            axis: axis,
            freezeRemaining: freezeRemaining,
          ),
        );
      }
    }

    return LevelDef(
      levelNumber: levelNumber,
      rows: size,
      cols: size,
      exits: exits,
      blocks: blocks,
    );
  }

  static List<ExitGate> _buildDistinctExits(
    int size,
    List<BlockColor> colors,
    Random rng,
  ) {
    final sides = List<ExitSide>.from(ExitSide.values)..shuffle(rng);
    final usedByAxis = <bool, List<bool>>{
      true: List<bool>.filled(size, false),
      false: List<bool>.filled(size, false),
    };
    final exits = <ExitGate>[];

    for (var i = 0; i < colors.length; i++) {
      final side = sides[i % sides.length];
      final isHorizontalEdge = side == ExitSide.top || side == ExitSide.bottom;
      final slots = usedByAxis[isHorizontalEdge]!;
      const len = 1;
      final candidates = <int>[];
      for (var s = 0; s <= size - len; s++) {
        var ok = true;
        for (var k = s; k < s + len; k++) {
          if (slots[k]) {
            ok = false;
            break;
          }
        }
        if (ok) candidates.add(s);
      }
      if (candidates.isEmpty) continue;
      final start = candidates[rng.nextInt(candidates.length)];
      for (var k = start; k < start + len; k++) {
        slots[k] = true;
      }
      exits.add(
        ExitGate(
          side: side,
          start: start,
          length: len,
          color: colors[i],
        ),
      );
    }
    return exits;
  }
}
