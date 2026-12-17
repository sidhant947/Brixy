import 'package:material_ui/material_ui.dart';

enum BlockColor {
  red(
    fill: Color(0xFFFF4D5A),
    highlight: Color(0xFFFF8A93),
    shadow: Color(0xFFC41E2B),
  ),
  blue(
    fill: Color(0xFF3399FF),
    highlight: Color(0xFF7CC0FF),
    shadow: Color(0xFF1462B8),
  ),
  green(
    fill: Color(0xFF2ED573),
    highlight: Color(0xFF7AE8A8),
    shadow: Color(0xFF18964B),
  ),
  yellow(
    fill: Color(0xFFFFC312),
    highlight: Color(0xFFFFDF73),
    shadow: Color(0xFFC98E00),
  ),
  purple(
    fill: Color(0xFFA55EEA),
    highlight: Color(0xFFC89AF2),
    shadow: Color(0xFF712FB5),
  ),
  orange(
    fill: Color(0xFFFF7F50),
    highlight: Color(0xFFFFAF91),
    shadow: Color(0xFFC94A1E),
  );

  const BlockColor({
    required this.fill,
    required this.highlight,
    required this.shadow,
  });

  final Color fill;
  final Color highlight;
  final Color shadow;
}

enum BlockAxis { both, horizontal, vertical }

enum ExitSide { top, bottom, left, right }

class GridPos {
  const GridPos(this.row, this.col);

  final int row;
  final int col;

  GridPos operator +(GridPos other) => GridPos(row + other.row, col + other.col);

  @override
  bool operator ==(Object other) =>
      other is GridPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

class BlockState {
  const BlockState({
    required this.id,
    required this.cells,
    required this.row,
    required this.col,
    required this.color,
    this.innerColor,
    this.axis = BlockAxis.both,
    this.freezeRemaining = 0,
  });

  final String id;
  final List<GridPos> cells;
  final int row;
  final int col;
  final BlockColor color;
  final BlockColor? innerColor;
  final BlockAxis axis;
  final int freezeRemaining;

  bool get isFrozen => freezeRemaining > 0;

  Iterable<GridPos> occupiedAt([int? r, int? c]) {
    final baseRow = r ?? row;
    final baseCol = c ?? col;
    return cells.map((cell) => GridPos(baseRow + cell.row, baseCol + cell.col));
  }

  BlockState copyWith({
    int? row,
    int? col,
    BlockColor? color,
    BlockColor? Function()? innerColor,
    int? freezeRemaining,
  }) {
    return BlockState(
      id: id,
      cells: cells,
      row: row ?? this.row,
      col: col ?? this.col,
      color: color ?? this.color,
      innerColor: innerColor != null ? innerColor() : this.innerColor,
      axis: axis,
      freezeRemaining: freezeRemaining ?? this.freezeRemaining,
    );
  }
}

class ExitGate {
  const ExitGate({
    required this.side,
    required this.start,
    required this.length,
    required this.color,
  });

  final ExitSide side;
  final int start;
  final int length;
  final BlockColor color;
}

class LevelDef {
  const LevelDef({
    required this.levelNumber,
    required this.rows,
    required this.cols,
    required this.exits,
    required this.blocks,
    this.maxMoves,
    this.timeLimitSeconds,
  });

  final int levelNumber;
  final int rows;
  final int cols;
  final List<ExitGate> exits;
  final List<BlockState> blocks;
  final int? maxMoves;
  final int? timeLimitSeconds;
}

enum PuzzleDifficulty {
  easy(
    label: 'Easy',
    minLevel: 11,
    maxLevel: 40,
    color: Color(0xFF10B981),
    darkColor: Color(0xFF047857),
  ),
  medium(
    label: 'Medium',
    minLevel: 41,
    maxLevel: 120,
    color: Color(0xFF3897F0),
    darkColor: Color(0xFF1E6BB8),
  ),
  hard(
    label: 'Hard',
    minLevel: 121,
    maxLevel: 300,
    color: Color(0xFFFFA502),
    darkColor: Color(0xFFCC8400),
  ),
  expert(
    label: 'Expert',
    minLevel: 301,
    maxLevel: 749,
    color: Color(0xFFFF4757),
    darkColor: Color(0xFFC0392B),
  ),
  master(
    label: 'Master',
    minLevel: 750,
    maxLevel: 1000,
    color: Color(0xFF8E44AD),
    darkColor: Color(0xFF6C3483),
  );

  final String label;
  final int minLevel;
  final int maxLevel;
  final Color color;
  final Color darkColor;

  const PuzzleDifficulty({
    required this.label,
    required this.minLevel,
    required this.maxLevel,
    required this.color,
    required this.darkColor,
  });
}
