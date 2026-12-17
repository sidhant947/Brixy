import 'dart:collection';
import 'block_engine.dart';
import '../models/game_models.dart';

String _stateKey(GameState state) {
  final parts = state.blocks
      .map((b) =>
          '${b.id}:${b.row},${b.col},${b.color.name},${b.innerColor?.name ?? ""},${b.freezeRemaining}')
      .toList()
    ..sort();
  return parts.join('|');
}

int _heuristicScore(GameState state, {bool exited = false}) {
  var layers = 0;
  var frozen = 0;
  var distSum = 0;
  for (final b in state.blocks) {
    layers += b.innerColor != null ? 2 : 1;
    if (b.isFrozen) frozen++;
    var best = state.level.rows + state.level.cols;
    for (final g in state.level.exits) {
      if (g.color != b.color) continue;
      final d = switch (g.side) {
        ExitSide.top => b.row,
        ExitSide.bottom => state.level.rows - 1 - b.row,
        ExitSide.left => b.col,
        ExitSide.right => state.level.cols - 1 - b.col,
      };
      if (d < best) best = d;
    }
    distSum += best;
  }
  return state.movesUsed +
      layers * 6 +
      frozen * 4 +
      distSum * 2 -
      (exited ? 12 : 0);
}

int? solveMoves(LevelDef level, {int maxStates = 12000}) {
  final initial = GameState.initial(level);
  if (initial.isWon) return 0;

  final visited = <String>{_stateKey(initial)};
  final buckets = SplayTreeMap<int, Queue<GameState>>();

  void push(GameState s, {bool exited = false}) {
    final score = _heuristicScore(s, exited: exited);
    buckets.putIfAbsent(score, Queue<GameState>.new).add(s);
  }

  push(initial);

  while (buckets.isNotEmpty && visited.length < maxStates) {
    final firstKey = buckets.firstKey()!;
    final queue = buckets[firstKey]!;
    final current = queue.removeFirst();
    if (queue.isEmpty) {
      buckets.remove(firstKey);
    }

    var foundDirectClear = false;
    for (final block in current.blocks) {
      if (block.isFrozen || block.innerColor != null) continue;
      for (final horizontal in [true, false]) {
        final bounds = current.slideBounds(block.id, horizontal: horizontal);
        for (final isMin in [true, false]) {
          final exitGate = isMin ? bounds.minExit : bounds.maxExit;
          if (exitGate == null) continue;
          final delta = isMin ? bounds.minDelta : bounds.maxDelta;
          final targetRow = block.row + (horizontal ? 0 : delta);
          final targetCol = block.col + (horizontal ? delta : 0);
          final result = current.applyMove(
            block.id,
            targetRow: targetRow,
            targetCol: targetCol,
            exitGate: exitGate,
          );
          final next = result.state;
          if (next.isWon) return next.movesUsed;
          if (next.isLost) continue;
          final key = _stateKey(next);
          if (visited.add(key)) {
            push(next, exited: true);
          }
          foundDirectClear = true;
          break;
        }
        if (foundDirectClear) break;
      }
      if (foundDirectClear) break;
    }
    if (foundDirectClear && current.blocks.length > 8) continue;

    for (final block in current.blocks) {
      if (block.isFrozen) continue;

      for (final horizontal in [true, false]) {
        final bounds = current.slideBounds(block.id, horizontal: horizontal);
        if (bounds.minDelta == 0 &&
            bounds.maxDelta == 0 &&
            bounds.minExit == null &&
            bounds.maxExit == null) {
          continue;
        }

        final candidateDeltas = <int>{bounds.minDelta, bounds.maxDelta};
        for (final gate in level.exits) {
          if (gate.color != block.color) continue;
          if (horizontal &&
              (gate.side == ExitSide.top || gate.side == ExitSide.bottom)) {
            for (var target = gate.start;
                target < gate.start + gate.length;
                target++) {
              final d = target - block.col;
              if (d >= bounds.minDelta && d <= bounds.maxDelta) {
                candidateDeltas.add(d);
              }
            }
          } else if (!horizontal &&
              (gate.side == ExitSide.left || gate.side == ExitSide.right)) {
            for (var target = gate.start;
                target < gate.start + gate.length;
                target++) {
              final d = target - block.row;
              if (d >= bounds.minDelta && d <= bounds.maxDelta) {
                candidateDeltas.add(d);
              }
            }
          }
        }

        for (final delta in candidateDeltas) {
          final targetRow = block.row + (horizontal ? 0 : delta);
          final targetCol = block.col + (horizontal ? delta : 0);

          ExitGate? exitGate;
          if (delta == bounds.minDelta && bounds.minExit != null) {
            exitGate = bounds.minExit;
          } else if (delta == bounds.maxDelta && bounds.maxExit != null) {
            exitGate = bounds.maxExit;
          }

          if (delta == 0 && exitGate == null) continue;

          final result = current.applyMove(
            block.id,
            targetRow: targetRow,
            targetCol: targetCol,
            exitGate: exitGate,
          );
          final next = result.state;
          if (next.isWon) return next.movesUsed;
          if (next.isLost) continue;

          final key = _stateKey(next);
          if (visited.add(key)) {
            push(next, exited: result.exited);
          }
        }
      }
    }
  }
  return null;
}
