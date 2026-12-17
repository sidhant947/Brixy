import '../models/game_models.dart';

class SlideBounds {
  const SlideBounds({
    required this.minDelta,
    required this.maxDelta,
    this.minExit,
    this.maxExit,
  });

  final int minDelta;
  final int maxDelta;
  final ExitGate? minExit;
  final ExitGate? maxExit;
}

class MoveResult {
  const MoveResult({
    required this.state,
    required this.exited,
    required this.peeled,
    this.exitGate,
    this.clearedColor,
    this.unlockedBlockIds = const [],
  });

  final GameState state;
  final bool exited;
  final bool peeled;
  final ExitGate? exitGate;
  final BlockColor? clearedColor;
  final List<String> unlockedBlockIds;
}

class GameState {
  const GameState({
    required this.level,
    required this.blocks,
    this.movesUsed = 0,
    this.timedOut = false,
  });

  factory GameState.initial(LevelDef level) {
    return GameState(
      level: level,
      blocks: List<BlockState>.from(level.blocks),
    );
  }

  final LevelDef level;
  final List<BlockState> blocks;
  final int movesUsed;
  final bool timedOut;

  bool get isWon => blocks.isEmpty;

  bool get isLost =>
      !isWon &&
      (timedOut || (level.maxMoves != null && movesUsed >= level.maxMoves!));

  int? get movesRemaining =>
      level.maxMoves == null ? null : (level.maxMoves! - movesUsed).clamp(0, level.maxMoves!);

  BlockState? blockById(String id) {
    for (final b in blocks) {
      if (b.id == id) return b;
    }
    return null;
  }

  bool canPlace(String movingId, int targetRow, int targetCol) {
    final moving = blockById(movingId);
    if (moving == null) return false;
    final occupiedByOthers = <GridPos>{};
    for (final b in blocks) {
      if (b.id == movingId) continue;
      occupiedByOthers.addAll(b.occupiedAt());
    }
    for (final pos in moving.occupiedAt(targetRow, targetCol)) {
      if (pos.row < 0 ||
          pos.row >= level.rows ||
          pos.col < 0 ||
          pos.col >= level.cols) {
        return false;
      }
      if (occupiedByOthers.contains(pos)) {
        return false;
      }
    }
    return true;
  }

  ExitGate? matchingExitAt(BlockState block, int r, int c, ExitSide side) {
    final cells = block.occupiedAt(r, c).toList();
    int minRow = cells.first.row;
    int maxRow = cells.first.row;
    int minCol = cells.first.col;
    int maxCol = cells.first.col;
    for (final cell in cells) {
      if (cell.row < minRow) minRow = cell.row;
      if (cell.row > maxRow) maxRow = cell.row;
      if (cell.col < minCol) minCol = cell.col;
      if (cell.col > maxCol) maxCol = cell.col;
    }

    final flush = switch (side) {
      ExitSide.top => minRow == 0,
      ExitSide.bottom => maxRow == level.rows - 1,
      ExitSide.left => minCol == 0,
      ExitSide.right => maxCol == level.cols - 1,
    };
    if (!flush) return null;

    final spanStart =
        (side == ExitSide.top || side == ExitSide.bottom) ? minCol : minRow;
    final spanEnd =
        (side == ExitSide.top || side == ExitSide.bottom) ? maxCol : maxRow;

    for (final gate in level.exits) {
      if (gate.side == side &&
          gate.color == block.color &&
          spanStart >= gate.start &&
          spanEnd <= gate.start + gate.length - 1) {
        return gate;
      }
    }
    return null;
  }

  SlideBounds slideBounds(String blockId, {required bool horizontal}) {
    final block = blockById(blockId);
    if (block == null) {
      return const SlideBounds(minDelta: 0, maxDelta: 0);
    }
    return slideBoundsAt(blockId, block.row, block.col, horizontal: horizontal);
  }

  SlideBounds slideBoundsAt(
    String blockId,
    int baseRow,
    int baseCol, {
    required bool horizontal,
  }) {
    final block = blockById(blockId);
    if (block == null || block.isFrozen) {
      return const SlideBounds(minDelta: 0, maxDelta: 0);
    }
    if (horizontal && block.axis == BlockAxis.vertical) {
      return const SlideBounds(minDelta: 0, maxDelta: 0);
    }
    if (!horizontal && block.axis == BlockAxis.horizontal) {
      return const SlideBounds(minDelta: 0, maxDelta: 0);
    }

    int minDelta = 0;
    while (canPlace(
      blockId,
      baseRow + (horizontal ? 0 : minDelta - 1),
      baseCol + (horizontal ? minDelta - 1 : 0),
    )) {
      minDelta--;
    }

    int maxDelta = 0;
    while (canPlace(
      blockId,
      baseRow + (horizontal ? 0 : maxDelta + 1),
      baseCol + (horizontal ? maxDelta + 1 : 0),
    )) {
      maxDelta++;
    }

    final minExit = matchingExitAt(
      block,
      baseRow + (horizontal ? 0 : minDelta),
      baseCol + (horizontal ? minDelta : 0),
      horizontal ? ExitSide.left : ExitSide.top,
    );
    final maxExit = matchingExitAt(
      block,
      baseRow + (horizontal ? 0 : maxDelta),
      baseCol + (horizontal ? maxDelta : 0),
      horizontal ? ExitSide.right : ExitSide.bottom,
    );

    return SlideBounds(
      minDelta: minDelta,
      maxDelta: maxDelta,
      minExit: minExit,
      maxExit: maxExit,
    );
  }

  MoveResult applyMove(
    String blockId, {
    required int targetRow,
    required int targetCol,
    ExitGate? exitGate,
  }) {
    final block = blockById(blockId);
    if (block == null || block.isFrozen || isWon || isLost) {
      return MoveResult(state: this, exited: false, peeled: false);
    }

    final moved = targetRow != block.row || targetCol != block.col;

    if (exitGate != null) {
      final clearedColor = block.color;
      if (block.innerColor != null) {
        final nextBlocks = blocks.map((b) {
          if (b.id != blockId) return b;
          return b.copyWith(
            row: targetRow,
            col: targetCol,
            color: b.innerColor,
            innerColor: () => null,
          );
        }).toList();
        return MoveResult(
          state: GameState(
            level: level,
            blocks: nextBlocks,
            movesUsed: movesUsed + 1,
            timedOut: timedOut,
          ),
          exited: true,
          peeled: true,
          exitGate: exitGate,
          clearedColor: clearedColor,
        );
      }

      final unlocked = <String>[];
      final nextBlocks = <BlockState>[];
      for (final b in blocks) {
        if (b.id == blockId) continue;
        if (b.freezeRemaining > 0) {
          final nextFreeze = b.freezeRemaining - 1;
          if (nextFreeze == 0) unlocked.add(b.id);
          nextBlocks.add(b.copyWith(freezeRemaining: nextFreeze));
        } else {
          nextBlocks.add(b);
        }
      }
      return MoveResult(
        state: GameState(
          level: level,
          blocks: nextBlocks,
          movesUsed: movesUsed + 1,
          timedOut: timedOut,
        ),
        exited: true,
        peeled: false,
        exitGate: exitGate,
        clearedColor: clearedColor,
        unlockedBlockIds: unlocked,
      );
    }

    if (!moved || !canPlace(blockId, targetRow, targetCol)) {
      return MoveResult(state: this, exited: false, peeled: false);
    }

    final nextBlocks = blocks.map((b) {
      if (b.id != blockId) return b;
      return b.copyWith(row: targetRow, col: targetCol);
    }).toList();

    return MoveResult(
      state: GameState(
        level: level,
        blocks: nextBlocks,
        movesUsed: movesUsed + 1,
        timedOut: timedOut,
      ),
      exited: false,
      peeled: false,
    );
  }

  GameState withTimedOut() => GameState(
        level: level,
        blocks: blocks,
        movesUsed: movesUsed,
        timedOut: true,
      );
}
