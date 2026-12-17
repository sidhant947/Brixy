import 'dart:math';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import '../services/block_engine.dart';
import '../services/haptics.dart';
import '../services/sound_service.dart';
import '../models/app_theme.dart';
import '../models/game_models.dart';

class BoardWidget extends StatefulWidget {
  const BoardWidget({
    super.key,
    required this.state,
    required this.theme,
    required this.onMove,
  });

  final GameState state;
  final AppThemeData theme;
  final ValueChanged<MoveResult> onMove;

  @override
  State<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends State<BoardWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final Random _rng = Random();

  String? _activeBlockId;
  double _dragRow = 0;
  double _dragCol = 0;
  int _lastStepRow = 0;
  int _lastStepCol = 0;
  bool _hitMinX = false;
  bool _hitMaxX = false;
  bool _hitMinY = false;
  bool _hitMaxY = false;
  int _comboCount = 0;
  DateTime? _lastExitTime;
  double _boardTrauma = 0;
  double _boardShakePhase = 0;
  ExitGate? _anticipationGate;
  double _anticipationStrength = 0;

  final Map<String, _BlockJuice> _juice = {};
  final List<_Particle> _particles = [];
  final List<_ExitingBlock> _exiting = [];
  final Map<ExitGate, double> _gatePulses = {};
  final List<_FloatingText> _floatingTexts = [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;

    bool keepAlive = false;

    for (final entry in _juice.entries.toList()) {
      final j = entry.value;
      j.squash *= pow(0.001, dt).toDouble();
      j.shake *= pow(0.0005, dt).toDouble();
      j.shakePhase += dt * 45;
      j.offsetX *= pow(0.0001, dt).toDouble();
      j.offsetY *= pow(0.0001, dt).toDouble();
      j.flash = (j.flash - dt * 5.0).clamp(0.0, 1.0);
      if (j.squash.abs() < 0.003 &&
          j.shake.abs() < 0.003 &&
          j.offsetX.abs() < 0.3 &&
          j.offsetY.abs() < 0.3 &&
          j.flash <= 0.01) {
        _juice.remove(entry.key);
      } else {
        keepAlive = true;
      }
    }

    if (_boardTrauma > 0) {
      _boardTrauma = (_boardTrauma - dt * 2.8).clamp(0.0, 1.0);
      _boardShakePhase += dt * 36.0;
      if (_boardTrauma > 0) {
        keepAlive = true;
      }
    }

    for (final gate in _gatePulses.keys.toList()) {
      final next = (_gatePulses[gate]! - dt * 3.2);
      if (next <= 0) {
        _gatePulses.remove(gate);
      } else {
        _gatePulses[gate] = next;
        keepAlive = true;
      }
    }

    for (var i = _floatingTexts.length - 1; i >= 0; i--) {
      final ft = _floatingTexts[i];
      ft.life -= dt;
      if (ft.life <= 0) {
        _floatingTexts.removeAt(i);
      } else {
        ft.y -= 32 * dt;
        keepAlive = true;
      }
    }

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
      } else {
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.vy += 420 * dt;
        keepAlive = true;
      }
    }

    for (var i = _exiting.length - 1; i >= 0; i--) {
      final e = _exiting[i];
      e.progress += dt / 0.18;
      if (e.progress >= 1.0) {
        _exiting.removeAt(i);
      } else {
        keepAlive = true;
      }
    }

    if (!keepAlive) {
      _ticker.stop();
    }
    setState(() {});
  }

  _BlockJuice _getJuice(String id) => _juice.putIfAbsent(id, _BlockJuice.new);

  void _triggerSquash(String id, double amount) {
    _getJuice(id).squash = amount;
    _ensureTicking();
  }

  void _triggerShake(String id) {
    _getJuice(id).shake = 1.0;
    _ensureTicking();
  }

  void _addTrauma(double amount) {
    _boardTrauma = (_boardTrauma + amount).clamp(0.0, 1.0);
    _ensureTicking();
  }

  void _spawnBurst(
    Offset center,
    BlockColor color, {
    int count = 22,
    Color? overrideColor,
  }) {
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 70 + _rng.nextDouble() * 190;
      _particles.add(
        _Particle(
          x: center.dx,
          y: center.dy,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed - 60,
          radius: 3 + _rng.nextDouble() * 4.5,
          color: overrideColor ?? (i.isEven ? color.fill : color.highlight),
          life: 0.35 + _rng.nextDouble() * 0.25,
          maxLife: 0.6,
        ),
      );
    }
    _ensureTicking();
  }

  void _spawnConfetti(_BoardMetrics m) {
    final center = Offset(
      m.origin.dx + m.gridWidth / 2,
      m.origin.dy + m.gridHeight / 2,
    );
    const colors = [
      Color(0xFF34D399),
      Color(0xFFFBBF24),
      Color(0xFF60A5FA),
      Color(0xFFF472B6),
      Color(0xFFA78BFA),
    ];
    for (var i = 0; i < 42; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 110 + _rng.nextDouble() * 240;
      _particles.add(
        _Particle(
          x: center.dx,
          y: center.dy,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed - 120,
          radius: 3.5 + _rng.nextDouble() * 4.5,
          color: colors[i % colors.length],
          life: 0.65 + _rng.nextDouble() * 0.35,
          maxLife: 1.0,
        ),
      );
    }
    _ensureTicking();
  }

  _BoardMetrics _metrics(Size size) {
    final level = widget.state.level;
    final totalCols = level.cols + 0.78;
    final totalRows = level.rows + 0.78;
    final cellSize = min(size.width / totalCols, size.height / totalRows);
    final gridWidth = level.cols * cellSize;
    final gridHeight = level.rows * cellSize;
    final origin = Offset(
      (size.width - gridWidth) / 2,
      (size.height - gridHeight) / 2,
    );
    return _BoardMetrics(
      cellSize: cellSize,
      origin: origin,
      gridWidth: gridWidth,
      gridHeight: gridHeight,
      frameThickness: cellSize * 0.34,
    );
  }

  String? _hitTestBlock(Offset localPos, _BoardMetrics m) {
    final col = ((localPos.dx - m.origin.dx) / m.cellSize).floor();
    final row = ((localPos.dy - m.origin.dy) / m.cellSize).floor();
    for (final block in widget.state.blocks) {
      for (final cell in block.occupiedAt()) {
        if (cell.row == row && cell.col == col) {
          return block.id;
        }
      }
    }
    return null;
  }

  Offset _gateCenter(ExitGate gate, _BoardMetrics m) {
    final mid = (gate.start + gate.length / 2) * m.cellSize;
    return switch (gate.side) {
      ExitSide.top => Offset(m.origin.dx + mid, m.origin.dy),
      ExitSide.bottom => Offset(m.origin.dx + mid, m.origin.dy + m.gridHeight),
      ExitSide.left => Offset(m.origin.dx, m.origin.dy + mid),
      ExitSide.right => Offset(m.origin.dx + m.gridWidth, m.origin.dy + mid),
    };
  }

  void _completeExit(
    BlockState block,
    int targetRow,
    int targetCol,
    ExitGate gate,
    _BoardMetrics m,
  ) {
    final result = widget.state.applyMove(
      block.id,
      targetRow: targetRow,
      targetCol: targetCol,
      exitGate: gate,
    );
    if (!result.peeled) {
      _exiting.add(
        _ExitingBlock(
          block: block.copyWith(row: targetRow, col: targetCol),
          side: gate.side,
        ),
      );
    } else {
      _triggerSquash(block.id, -0.14);
      _getJuice(block.id).flash = 1.0;
    }
    _anticipationGate = null;
    _anticipationStrength = 0;
    _addTrauma(0.28);
    final gatePos = _gateCenter(gate, m);
    _gatePulses[gate] = 1.0;
    _spawnBurst(gatePos, result.clearedColor ?? block.color);

    final now = DateTime.now();
    if (_lastExitTime != null &&
        now.difference(_lastExitTime!).inMilliseconds < 2500) {
      _comboCount++;
    } else {
      _comboCount = 1;
    }
    _lastExitTime = now;
    if (_comboCount >= 2) {
      _floatingTexts.add(
        _FloatingText(
          text: 'COMBO x$_comboCount!',
          x: gatePos.dx.clamp(m.origin.dx + 44, m.origin.dx + m.gridWidth - 44),
          y: gatePos.dy.clamp(m.origin.dy + 16, m.origin.dy + m.gridHeight - 16),
          color: (result.clearedColor ?? block.color).highlight,
          life: 0.85,
          maxLife: 0.85,
        ),
      );
    }

    for (final unlockedId in result.unlockedBlockIds) {
      _triggerSquash(unlockedId, 0.16);
      _getJuice(unlockedId).flash = 0.85;
      _addTrauma(0.35);
      final unlocked = result.state.blockById(unlockedId);
      if (unlocked != null) {
        final cells = unlocked.occupiedAt().toList();
        final avgRow =
            cells.fold<double>(0, (s, c) => s + c.row + 0.5) / cells.length;
        final avgCol =
            cells.fold<double>(0, (s, c) => s + c.col + 0.5) / cells.length;
        _spawnBurst(
          Offset(
            m.origin.dx + avgCol * m.cellSize,
            m.origin.dy + avgRow * m.cellSize,
          ),
          unlocked.color,
          count: 14,
          overrideColor: const Color(0xFFBAE6FD),
        );
      }
    }
    if (result.state.isWon) {
      _addTrauma(0.65);
      _spawnConfetti(m);
    }
    _activeBlockId = null;
    widget.onMove(result);
  }

  void _onPanStart(DragStartDetails details, _BoardMetrics m) {
    if (widget.state.isWon || widget.state.isLost) return;
    final id = _hitTestBlock(details.localPosition, m);
    if (id == null) return;
    final block = widget.state.blockById(id);
    if (block == null) return;

    if (block.isFrozen) {
      _triggerShake(id);
      Haptics.light();
      SoundService.bump();
      return;
    }

    setState(() {
      _activeBlockId = id;
      _dragRow = block.row.toDouble();
      _dragCol = block.col.toDouble();
      _lastStepRow = block.row;
      _lastStepCol = block.col;
      _hitMinX = false;
      _hitMaxX = false;
      _hitMinY = false;
      _hitMaxY = false;
    });
    _triggerSquash(id, 0.08);
  }

  void _onPanUpdate(DragUpdateDetails details, _BoardMetrics m) {
    final id = _activeBlockId;
    if (id == null) return;
    final block = widget.state.blockById(id);
    if (block == null) return;

    var dx = details.delta.dx / m.cellSize;
    var dy = details.delta.dy / m.cellSize;
    if (block.axis == BlockAxis.horizontal) dy = 0;
    if (block.axis == BlockAxis.vertical) dx = 0;

    if (dx.abs() >= dy.abs()) {
      if (!_stepHorizontal(block, dx, m) && dy != 0) {
        _stepVertical(block, dy, m);
      }
    } else {
      if (!_stepVertical(block, dy, m) && dx != 0) {
        _stepHorizontal(block, dx, m);
      }
    }

    if (mounted && _activeBlockId != null) {
      setState(() {});
    }
  }

  bool _stepHorizontal(BlockState block, double dx, _BoardMetrics m) {
    if (dx == 0) return false;
    var baseRow = _dragRow.round();
    if (!widget.state.canPlace(block.id, baseRow, _dragCol.round())) {
      baseRow = block.row;
      if (!widget.state.canPlace(block.id, baseRow, _dragCol.round())) {
        return false;
      }
    }

    final baseCol = _dragCol.round();
    final hBounds = widget.state.slideBoundsAt(
      block.id,
      baseRow,
      baseCol,
      horizontal: true,
    );
    final canMove = hBounds.minDelta != 0 ||
        hBounds.maxDelta != 0 ||
        hBounds.minExit != null ||
        hBounds.maxExit != null;
    if (canMove) {
      _dragRow = baseRow.toDouble();
    }
    final minCol = baseCol + hBounds.minDelta;
    final maxCol = baseCol + hBounds.maxDelta;
    final nextCol = _dragCol + dx;

    if (hBounds.minExit != null && nextCol <= minCol - 0.32) {
      _completeExit(block, baseRow, minCol, hBounds.minExit!, m);
      return true;
    }
    if (hBounds.maxExit != null && nextCol >= maxCol + 0.32) {
      _completeExit(block, baseRow, maxCol, hBounds.maxExit!, m);
      return true;
    }

    final minAllowed = hBounds.minExit != null ? minCol - 0.35 : minCol.toDouble();
    final maxAllowed = hBounds.maxExit != null ? maxCol + 0.35 : maxCol.toDouble();
    _dragCol = nextCol.clamp(minAllowed, maxAllowed);
    final stepCol = _dragCol.round();
    if (stepCol != _lastStepCol) {
      _lastStepCol = stepCol;
      Haptics.select();
    }

    if (hBounds.minExit != null && nextCol < minCol) {
      _anticipationGate = hBounds.minExit;
      _anticipationStrength = ((minCol - nextCol) / 0.32).clamp(0.0, 1.0);
    } else if (hBounds.maxExit != null && nextCol > maxCol) {
      _anticipationGate = hBounds.maxExit;
      _anticipationStrength = ((nextCol - maxCol) / 0.32).clamp(0.0, 1.0);
    } else if (_anticipationGate == hBounds.minExit ||
        _anticipationGate == hBounds.maxExit) {
      _anticipationGate = null;
      _anticipationStrength = 0;
    }

    if (nextCol < minCol && !_hitMinX) {
      _hitMinX = true;
      _triggerSquash(block.id, -0.07);
      Haptics.light();
      SoundService.bump();
    } else if (nextCol >= minCol) {
      _hitMinX = false;
    }
    if (nextCol > maxCol && !_hitMaxX) {
      _hitMaxX = true;
      _triggerSquash(block.id, -0.07);
      Haptics.light();
      SoundService.bump();
    } else if (nextCol <= maxCol) {
      _hitMaxX = false;
    }
    return canMove;
  }

  bool _stepVertical(BlockState block, double dy, _BoardMetrics m) {
    if (dy == 0) return false;
    var baseCol = _dragCol.round();
    if (!widget.state.canPlace(block.id, _dragRow.round(), baseCol)) {
      baseCol = block.col;
      if (!widget.state.canPlace(block.id, _dragRow.round(), baseCol)) {
        return false;
      }
    }

    final baseRow = _dragRow.round();
    final vBounds = widget.state.slideBoundsAt(
      block.id,
      baseRow,
      baseCol,
      horizontal: false,
    );
    final canMove = vBounds.minDelta != 0 ||
        vBounds.maxDelta != 0 ||
        vBounds.minExit != null ||
        vBounds.maxExit != null;
    if (canMove) {
      _dragCol = baseCol.toDouble();
    }
    final minRow = baseRow + vBounds.minDelta;
    final maxRow = baseRow + vBounds.maxDelta;
    final nextRow = _dragRow + dy;

    if (vBounds.minExit != null && nextRow <= minRow - 0.32) {
      _completeExit(block, minRow, baseCol, vBounds.minExit!, m);
      return true;
    }
    if (vBounds.maxExit != null && nextRow >= maxRow + 0.32) {
      _completeExit(block, maxRow, baseCol, vBounds.maxExit!, m);
      return true;
    }

    final minAllowed = vBounds.minExit != null ? minRow - 0.35 : minRow.toDouble();
    final maxAllowed = vBounds.maxExit != null ? maxRow + 0.35 : maxRow.toDouble();
    _dragRow = nextRow.clamp(minAllowed, maxAllowed);
    final stepRow = _dragRow.round();
    if (stepRow != _lastStepRow) {
      _lastStepRow = stepRow;
      Haptics.select();
    }

    if (vBounds.minExit != null && nextRow < minRow) {
      _anticipationGate = vBounds.minExit;
      _anticipationStrength = ((minRow - nextRow) / 0.32).clamp(0.0, 1.0);
    } else if (vBounds.maxExit != null && nextRow > maxRow) {
      _anticipationGate = vBounds.maxExit;
      _anticipationStrength = ((nextRow - maxRow) / 0.32).clamp(0.0, 1.0);
    } else if (_anticipationGate == vBounds.minExit ||
        _anticipationGate == vBounds.maxExit) {
      _anticipationGate = null;
      _anticipationStrength = 0;
    }

    if (nextRow < minRow && !_hitMinY) {
      _hitMinY = true;
      _triggerSquash(block.id, -0.07);
      Haptics.light();
      SoundService.bump();
    } else if (nextRow >= minRow) {
      _hitMinY = false;
    }
    if (nextRow > maxRow && !_hitMaxY) {
      _hitMaxY = true;
      _triggerSquash(block.id, -0.07);
      Haptics.light();
      SoundService.bump();
    } else if (nextRow <= maxRow) {
      _hitMaxY = false;
    }
    return canMove;
  }

  void _onPanEnd(DragEndDetails details, _BoardMetrics m) {
    final id = _activeBlockId;
    if (id == null) return;
    final block = widget.state.blockById(id);
    final endRow = _dragRow;
    final endCol = _dragCol;

    setState(() {
      _activeBlockId = null;
      _anticipationGate = null;
      _anticipationStrength = 0;
    });

    if (block == null) return;

    var targetRow = endRow.round();
    var targetCol = endCol.round();
    if (!widget.state.canPlace(id, targetRow, targetCol)) {
      targetRow = block.row;
      targetCol = block.col;
    }

    final hBounds = widget.state.slideBoundsAt(
      id,
      targetRow,
      targetCol,
      horizontal: true,
    );
    if (hBounds.minExit != null && endCol < targetCol - 0.22) {
      _completeExit(block, targetRow, targetCol, hBounds.minExit!, m);
      return;
    }
    if (hBounds.maxExit != null && endCol > targetCol + 0.22) {
      _completeExit(block, targetRow, targetCol, hBounds.maxExit!, m);
      return;
    }

    final vBounds = widget.state.slideBoundsAt(
      id,
      targetRow,
      targetCol,
      horizontal: false,
    );
    if (vBounds.minExit != null && endRow < targetRow - 0.22) {
      _completeExit(block, targetRow, targetCol, vBounds.minExit!, m);
      return;
    }
    if (vBounds.maxExit != null && endRow > targetRow + 0.22) {
      _completeExit(block, targetRow, targetCol, vBounds.maxExit!, m);
      return;
    }

    final j = _getJuice(id);
    j.offsetX = (endCol - targetCol) * m.cellSize;
    j.offsetY = (endRow - targetRow) * m.cellSize;
    _triggerSquash(id, -0.07);
    if (targetRow != block.row || targetCol != block.col) {
      final result = widget.state.applyMove(
        id,
        targetRow: targetRow,
        targetCol: targetCol,
      );
      widget.onMove(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final m = _metrics(size);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _onPanStart(d, m),
          onPanUpdate: (d) => _onPanUpdate(d, m),
          onPanEnd: (d) => _onPanEnd(d, m),
          onPanCancel: () => _onPanEnd(DragEndDetails(), m),
          child: CustomPaint(
            size: size,
            painter: _BoardPainter(
              state: widget.state,
              theme: widget.theme,
              metrics: m,
              activeBlockId: _activeBlockId,
              dragRow: _dragRow,
              dragCol: _dragCol,
              juice: _juice,
              particles: _particles,
              exiting: _exiting,
              gatePulses: _gatePulses,
              floatingTexts: _floatingTexts,
              boardShakeOffset: _boardTrauma > 0
                  ? Offset(
                      7.0 *
                          _boardTrauma *
                          _boardTrauma *
                          sin(_boardShakePhase * 1.7),
                      5.0 *
                          _boardTrauma *
                          _boardTrauma *
                          sin(_boardShakePhase * 2.3),
                    )
                  : Offset.zero,
              anticipationGate: _anticipationGate,
              anticipationStrength: _anticipationStrength,
            ),
          ),
        );
      },
    );
  }
}

class _BoardMetrics {
  const _BoardMetrics({
    required this.cellSize,
    required this.origin,
    required this.gridWidth,
    required this.gridHeight,
    required this.frameThickness,
  });

  final double cellSize;
  final Offset origin;
  final double gridWidth;
  final double gridHeight;
  final double frameThickness;
}

class _BlockJuice {
  double squash = 0;
  double shake = 0;
  double shakePhase = 0;
  double offsetX = 0;
  double offsetY = 0;
  double flash = 0;
}

class _FloatingText {
  _FloatingText({
    required this.text,
    required this.x,
    required this.y,
    required this.color,
    required this.life,
    required this.maxLife,
  });

  final String text;
  final double x;
  double y;
  final Color color;
  double life;
  final double maxLife;
}

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.color,
    required this.life,
    required this.maxLife,
  });

  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  final Color color;
  double life;
  final double maxLife;
}

class _ExitingBlock {
  _ExitingBlock({required this.block, required this.side});

  final BlockState block;
  final ExitSide side;
  double progress = 0;
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.state,
    required this.theme,
    required this.metrics,
    required this.activeBlockId,
    required this.dragRow,
    required this.dragCol,
    required this.juice,
    required this.particles,
    required this.exiting,
    required this.gatePulses,
    required this.floatingTexts,
    this.boardShakeOffset = Offset.zero,
    this.anticipationGate,
    this.anticipationStrength = 0,
  });

  final GameState state;
  final AppThemeData theme;
  final _BoardMetrics metrics;
  final String? activeBlockId;
  final double dragRow;
  final double dragCol;
  final Map<String, _BlockJuice> juice;
  final List<_Particle> particles;
  final List<_ExitingBlock> exiting;
  final Map<ExitGate, double> gatePulses;
  final List<_FloatingText> floatingTexts;
  final Offset boardShakeOffset;
  final ExitGate? anticipationGate;
  final double anticipationStrength;

  @override
  void paint(Canvas canvas, Size size) {
    if (boardShakeOffset != Offset.zero) {
      canvas.save();
      canvas.translate(boardShakeOffset.dx, boardShakeOffset.dy);
    }
    final m = metrics;
    final level = state.level;

    final frameRect = Rect.fromLTWH(
      m.origin.dx - m.frameThickness,
      m.origin.dy - m.frameThickness,
      m.gridWidth + m.frameThickness * 2,
      m.gridHeight + m.frameThickness * 2,
    );

    final isDark =
        ThemeData.estimateBrightnessForColor(theme.background) ==
        Brightness.dark;
    final frameBase = Color.lerp(
      theme.borderStrong,
      Colors.black,
      isDark ? 0.35 : 0.18,
    )!;
    final frameTop = Color.lerp(theme.surfaceVariant, theme.border, 0.35)!;
    final frameBottom = Color.lerp(
      theme.surfaceVariant,
      theme.borderStrong,
      0.55,
    )!;
    final gridBg = isDark
        ? Color.lerp(theme.background, Colors.black, 0.35)!
        : Color.lerp(theme.surfaceVariant, theme.border, 0.35)!;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        frameRect.translate(0, 7),
        Radius.circular(m.cellSize * 0.28),
      ),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, Radius.circular(m.cellSize * 0.24)),
      Paint()..color = frameBase,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          frameRect.left,
          frameRect.top,
          frameRect.width,
          frameRect.height - 3.5,
        ),
        Radius.circular(m.cellSize * 0.24),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [frameTop, frameBottom],
        ).createShader(frameRect),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        frameRect.deflate(1.5),
        Radius.circular(m.cellSize * 0.22),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: isDark ? 0.22 : 0.55),
    );

    final gridRect = Rect.fromLTWH(
      m.origin.dx,
      m.origin.dy,
      m.gridWidth,
      m.gridHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        gridRect.inflate(2.5),
        Radius.circular(m.cellSize * 0.1),
      ),
      Paint()..color = theme.borderStrong,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(gridRect, Radius.circular(m.cellSize * 0.08)),
      Paint()..color = gridBg,
    );

    final tileBevel = Paint()
      ..color = Color.lerp(gridBg, theme.surface, isDark ? 0.14 : 0.35)!;
    final tileInner = Paint()
      ..color = Color.lerp(gridBg, theme.background, isDark ? 0.22 : 0.28)!;
    final tileHighlight = Paint()
      ..color = Color.lerp(gridBg, Colors.white, isDark ? 0.10 : 0.45)!;
    for (var r = 0; r < level.rows; r++) {
      for (var c = 0; c < level.cols; c++) {
        final rect = Rect.fromLTWH(
          m.origin.dx + c * m.cellSize + 1.5,
          m.origin.dy + r * m.cellSize + 1.5,
          m.cellSize - 3,
          m.cellSize - 3,
        );
        final rr = RRect.fromRectAndRadius(rect, Radius.circular(m.cellSize * 0.08));
        canvas.drawRRect(rr, tileHighlight);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(rect.left + 1.5, rect.top + 1.5, rect.width - 1.5, rect.height - 1.5),
            Radius.circular(m.cellSize * 0.07),
          ),
          tileBevel,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(m.cellSize * 0.09),
            Radius.circular(m.cellSize * 0.05),
          ),
          tileInner,
        );
      }
    }

    final activeBlock = activeBlockId == null
        ? null
        : state.blockById(activeBlockId!);
    final activeColor = activeBlock?.color;

    if (activeBlock != null) {
      _paintValidLanes(canvas, activeBlock, m);
    }

    final remainingColors = <BlockColor>{
      for (final b in state.blocks) ...[
        b.color,
        if (b.innerColor != null) b.innerColor!,
      ],
      for (final ex in exiting) ex.block.color,
    };

    for (final gate in level.exits) {
      if (!remainingColors.contains(gate.color)) continue;
      _paintExitGate(
        canvas,
        gate,
        m,
        isActiveColor: activeColor == gate.color,
        pulse: max(
          gatePulses[gate] ?? 0.0,
          gate == anticipationGate ? anticipationStrength : 0.0,
        ),
      );
    }

    for (final ex in exiting) {
      final t = Curves.easeInCubic.transform(ex.progress.clamp(0.0, 1.0));
      final offset = switch (ex.side) {
        ExitSide.top => Offset(0, -m.cellSize * 1.6 * t),
        ExitSide.bottom => Offset(0, m.cellSize * 1.6 * t),
        ExitSide.left => Offset(-m.cellSize * 1.6 * t, 0),
        ExitSide.right => Offset(m.cellSize * 1.6 * t, 0),
      };
      canvas.save();
      canvas.clipRect(gridRect);
      canvas.translate(offset.dx, offset.dy);
      _paintBlock(canvas, ex.block, m, Offset.zero, 1.0 - t * 0.55, isSelected: false);
      canvas.restore();
    }

    for (final block in state.blocks) {
      if (block.id == activeBlockId) continue;
      _paintBlock(canvas, block, m, Offset.zero, 1.0, isSelected: false);
    }

    if (activeBlockId != null) {
      final active = state.blockById(activeBlockId!);
      if (active != null) {
        final dragOffset = Offset(
          (dragCol - active.col) * m.cellSize,
          (dragRow - active.row) * m.cellSize,
        );
        _paintBlock(canvas, active, m, dragOffset, 1.0, isSelected: true);
      }
    }

    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      final s = p.radius * (0.9 + 0.5 * alpha);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(p.x, p.y), width: s * 1.6, height: s * 1.6),
          const Radius.circular(1.5),
        ),
        Paint()..color = p.color.withValues(alpha: alpha),
      );
    }

    for (final ft in floatingTexts) {
      final alpha = (ft.life / ft.maxLife).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            fontSize: m.cellSize * 0.34,
            fontWeight: FontWeight.w900,
            color: ft.color.withValues(alpha: alpha),
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.55 * alpha),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(ft.x - tp.width / 2, ft.y - tp.height / 2));
    }
    if (boardShakeOffset != Offset.zero) {
      canvas.restore();
    }
  }

  void _paintValidLanes(Canvas canvas, BlockState active, _BoardMetrics m) {
    final baseRow = dragRow.round();
    final baseCol = dragCol.round();
    final lanePaint = Paint()
      ..color = active.color.highlight.withValues(alpha: 0.14);
    final cells = <GridPos>{};

    if (active.axis != BlockAxis.vertical) {
      final hb = state.slideBoundsAt(active.id, baseRow, baseCol, horizontal: true);
      for (var d = hb.minDelta; d <= hb.maxDelta; d++) {
        if (d == 0) continue;
        cells.addAll(active.occupiedAt(baseRow, baseCol + d));
      }
    }
    if (active.axis != BlockAxis.horizontal) {
      final vb = state.slideBoundsAt(active.id, baseRow, baseCol, horizontal: false);
      for (var d = vb.minDelta; d <= vb.maxDelta; d++) {
        if (d == 0) continue;
        cells.addAll(active.occupiedAt(baseRow + d, baseCol));
      }
    }

    for (final cell in cells) {
      if (cell.row < 0 ||
          cell.row >= state.level.rows ||
          cell.col < 0 ||
          cell.col >= state.level.cols) {
        continue;
      }
      final rect = Rect.fromLTWH(
        m.origin.dx + cell.col * m.cellSize + 3,
        m.origin.dy + cell.row * m.cellSize + 3,
        m.cellSize - 6,
        m.cellSize - 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(m.cellSize * 0.08)),
        lanePaint,
      );
    }
  }

  void _paintExitGate(
    Canvas canvas,
    ExitGate gate,
    _BoardMetrics m, {
    required bool isActiveColor,
    double pulse = 0.0,
  }) {
    final thickness = m.frameThickness * 0.88;
    final inset = m.cellSize * 0.04;
    late final Rect rect;
    switch (gate.side) {
      case ExitSide.top:
        rect = Rect.fromLTWH(
          m.origin.dx + gate.start * m.cellSize + inset,
          m.origin.dy - thickness,
          gate.length * m.cellSize - inset * 2,
          thickness,
        );
      case ExitSide.bottom:
        rect = Rect.fromLTWH(
          m.origin.dx + gate.start * m.cellSize + inset,
          m.origin.dy + m.gridHeight,
          gate.length * m.cellSize - inset * 2,
          thickness,
        );
      case ExitSide.left:
        rect = Rect.fromLTWH(
          m.origin.dx - thickness,
          m.origin.dy + gate.start * m.cellSize + inset,
          thickness,
          gate.length * m.cellSize - inset * 2,
        );
      case ExitSide.right:
        rect = Rect.fromLTWH(
          m.origin.dx + m.gridWidth,
          m.origin.dy + gate.start * m.cellSize + inset,
          thickness,
          gate.length * m.cellSize - inset * 2,
        );
    }

    final radius = Radius.circular(thickness * 0.34);
    if (pulse > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate((1.0 - pulse) * m.cellSize * 0.18 + 2),
          Radius.circular(thickness * 0.45),
        ),
        Paint()
          ..color = gate.color.highlight.withValues(alpha: pulse * 0.7)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.translate(0, 2), radius),
      Paint()..color = gate.color.shadow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = isActiveColor ? gate.color.highlight : gate.color.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(1.2), Radius.circular(thickness * 0.28)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: isActiveColor ? 0.85 : 0.3),
    );

    final triSize = thickness * 0.34;
    final center = rect.center;
    final angle = switch (gate.side) {
      ExitSide.right => 0.0,
      ExitSide.bottom => pi / 2,
      ExitSide.left => pi,
      ExitSide.top => -pi / 2,
    };
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final tri = Path()
      ..moveTo(triSize * 0.7, 0)
      ..lineTo(-triSize * 0.5, -triSize * 0.65)
      ..lineTo(-triSize * 0.5, triSize * 0.65)
      ..close();
    canvas.drawPath(
      tri.shift(const Offset(0, 1.2)),
      Paint()..color = const Color(0x44000000),
    );
    canvas.drawPath(tri, Paint()..color = Colors.white.withValues(alpha: 0.96));

    canvas.restore();
  }

  Path _buildPolyominoPath(
    List<GridPos> cells,
    _BoardMetrics m,
    Offset dragOffset,
    double inset,
  ) {
    final cellSet = cells.toSet();
    final edges = <(GridPos, GridPos)>[];

    for (final cell in cells) {
      final r = cell.row;
      final c = cell.col;
      if (!cellSet.contains(GridPos(r - 1, c))) {
        edges.add((GridPos(r, c), GridPos(r, c + 1)));
      }
      if (!cellSet.contains(GridPos(r, c + 1))) {
        edges.add((GridPos(r, c + 1), GridPos(r + 1, c + 1)));
      }
      if (!cellSet.contains(GridPos(r + 1, c))) {
        edges.add((GridPos(r + 1, c + 1), GridPos(r + 1, c)));
      }
      if (!cellSet.contains(GridPos(r, c - 1))) {
        edges.add((GridPos(r + 1, c), GridPos(r, c)));
      }
    }

    if (edges.isEmpty) return Path();

    final nextEdge = <GridPos, List<GridPos>>{};
    for (final (a, b) in edges) {
      nextEdge.putIfAbsent(a, () => []).add(b);
    }

    final loop = <GridPos>[];
    var current = edges.first.$1;
    var prev = edges.first.$1;
    for (var i = 0; i < edges.length; i++) {
      loop.add(current);
      final candidates = nextEdge[current]!;
      GridPos chosen = candidates.first;
      if (candidates.length > 1 && i > 0) {
        final inDr = current.row - prev.row;
        final inDc = current.col - prev.col;
        for (final cand in candidates) {
          final outDr = cand.row - current.row;
          final outDc = cand.col - current.col;
          if (inDr * outDc - inDc * outDr < 0) {
            chosen = cand;
            break;
          }
        }
      }
      prev = current;
      current = chosen;
    }

    final offsetPts = <Offset>[];
    for (var i = 0; i < loop.length; i++) {
      final pPrev = loop[(i - 1 + loop.length) % loop.length];
      final pCurr = loop[i];
      final pNext = loop[(i + 1) % loop.length];

      final d1r = (pCurr.row - pPrev.row).sign;
      final d1c = (pCurr.col - pPrev.col).sign;
      final d2r = (pNext.row - pCurr.row).sign;
      final d2c = (pNext.col - pCurr.col).sign;

      if (d1r == d2r && d1c == d2c) continue;

      final n1x = -d1r.toDouble();
      final n1y = d1c.toDouble();
      final n2x = -d2r.toDouble();
      final n2y = d2c.toDouble();

      final gx = m.origin.dx + pCurr.col * m.cellSize + dragOffset.dx + (n1x + n2x) * inset;
      final gy = m.origin.dy + pCurr.row * m.cellSize + dragOffset.dy + (n1y + n2y) * inset;
      offsetPts.add(Offset(gx, gy));
    }

    final path = Path();
    final radius = (m.cellSize * 0.22 - inset * 0.35).clamp(4.0, 18.0);
    final n = offsetPts.length;
    for (var i = 0; i < n; i++) {
      final pPrev = offsetPts[(i - 1 + n) % n];
      final pCurr = offsetPts[i];
      final pNext = offsetPts[(i + 1) % n];

      final vIn = pCurr - pPrev;
      final vOut = pNext - pCurr;
      final lenIn = vIn.distance;
      final lenOut = vOut.distance;
      final r = min(radius, min(lenIn, lenOut) * 0.45);

      final startPt = pCurr - (vIn / lenIn) * r;
      final endPt = pCurr + (vOut / lenOut) * r;

      if (i == 0) {
        path.moveTo(startPt.dx, startPt.dy);
      } else {
        path.lineTo(startPt.dx, startPt.dy);
      }
      path.quadraticBezierTo(pCurr.dx, pCurr.dy, endPt.dx, endPt.dy);
    }
    path.close();
    return path;
  }

  Offset _badgeAnchor(List<GridPos> cells, _BoardMetrics m, Offset dragOffset) {
    double sumX = 0;
    double sumY = 0;
    for (final cell in cells) {
      sumX += m.origin.dx + (cell.col + 0.5) * m.cellSize + dragOffset.dx;
      sumY += m.origin.dy + (cell.row + 0.5) * m.cellSize + dragOffset.dy;
    }
    final centroid = Offset(sumX / cells.length, sumY / cells.length);

    final cx = (centroid.dx - m.origin.dx - dragOffset.dx) / m.cellSize;
    final cy = (centroid.dy - m.origin.dy - dragOffset.dy) / m.cellSize;
    for (final cell in cells) {
      if (cx >= cell.col &&
          cx <= cell.col + 1 &&
          cy >= cell.row &&
          cy <= cell.row + 1) {
        return centroid;
      }
    }

    Offset best = centroid;
    double bestDist = double.infinity;
    for (final cell in cells) {
      final c = Offset(
        m.origin.dx + (cell.col + 0.5) * m.cellSize + dragOffset.dx,
        m.origin.dy + (cell.row + 0.5) * m.cellSize + dragOffset.dy,
      );
      final d = (c - centroid).distanceSquared;
      if (d < bestDist) {
        bestDist = d;
        best = c;
      }
    }
    return best;
  }

  void _paintBlock(
    Canvas canvas,
    BlockState block,
    _BoardMetrics m,
    Offset dragOffset,
    double scaleAlpha, {
    required bool isSelected,
  }) {
    final j = juice[block.id];
    final squash = j?.squash ?? 0.0;
    final shakeX = j != null ? sin(j.shakePhase) * j.shake * 5.0 : 0.0;
    final effectiveOffset = dragOffset + Offset(j?.offsetX ?? 0.0, j?.offsetY ?? 0.0);
    final liftScale = isSelected ? 1.045 : 1.0;

    final cells = block.occupiedAt().toList();
    final anchor = _badgeAnchor(cells, m, effectiveOffset);

    canvas.save();
    canvas.translate(anchor.dx + shakeX, anchor.dy);
    canvas.scale(
      (1.0 + squash) * scaleAlpha * liftScale,
      (1.0 - squash) * scaleAlpha * liftScale,
    );
    canvas.translate(-anchor.dx, -anchor.dy);

    final pad = m.cellSize * 0.03;
    final bodyPath = _buildPolyominoPath(cells, m, effectiveOffset, pad);

    if (isSelected) {
      canvas.drawPath(
        bodyPath.shift(Offset(0, m.cellSize * 0.08)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    canvas.drawPath(
      bodyPath,
      Paint()..color = block.color.fill.withValues(alpha: scaleAlpha),
    );

    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawPath(
      bodyPath.shift(Offset(m.cellSize * 0.025, m.cellSize * 0.045)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = m.cellSize * 0.09
        ..color = block.color.highlight.withValues(alpha: 0.65 * scaleAlpha),
    );
    canvas.drawPath(
      bodyPath.shift(Offset(-m.cellSize * 0.02, -m.cellSize * 0.055)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = m.cellSize * 0.11
        ..color = block.color.shadow.withValues(alpha: 0.55 * scaleAlpha),
    );

    final studR = m.cellSize * 0.16;
    final studFill = Paint()..color = block.color.fill.withValues(alpha: scaleAlpha);
    final studTop = Paint()
      ..color = Color.lerp(block.color.fill, block.color.highlight, 0.28)!
          .withValues(alpha: scaleAlpha);
    final studShadow = Paint()..color = block.color.shadow.withValues(alpha: 0.9 * scaleAlpha);
    final studSpec = Paint()
      ..color = Colors.white.withValues(alpha: 0.52 * scaleAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = m.cellSize * 0.032
      ..strokeCap = StrokeCap.round;
    for (final cell in cells) {
      final baseX = m.origin.dx + cell.col * m.cellSize + effectiveOffset.dx;
      final baseY = m.origin.dy + cell.row * m.cellSize + effectiveOffset.dy;
      for (final sy in [0.29, 0.71]) {
        for (final sx in [0.29, 0.71]) {
          final sc = Offset(baseX + m.cellSize * sx, baseY + m.cellSize * sy);
          canvas.drawCircle(sc + Offset(0, m.cellSize * 0.035), studR, studShadow);
          canvas.drawCircle(sc, studR, studFill);
          canvas.drawCircle(sc, studR * 0.78, studTop);
          canvas.drawArc(
            Rect.fromCircle(center: sc, radius: studR * 0.76),
            -pi * 0.85,
            pi * 0.65,
            false,
            studSpec,
          );
        }
      }
    }
    canvas.restore();

    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = block.color.shadow.withValues(alpha: 0.75 * scaleAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (isSelected) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * scaleAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8,
      );
    }

    if (block.innerColor != null) {
      final innerPath = _buildPolyominoPath(
        cells,
        m,
        effectiveOffset,
        m.cellSize * 0.24,
      );
      canvas.drawPath(
        innerPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..color = Colors.white.withValues(alpha: 0.92 * scaleAlpha),
      );
      canvas.drawPath(
        innerPath,
        Paint()..color = block.innerColor!.fill.withValues(alpha: scaleAlpha),
      );
    }

    if (block.axis != BlockAxis.both && !block.isFrozen) {
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      if (block.axis == BlockAxis.vertical) {
        canvas.rotate(pi / 2);
      }
      final tip = m.cellSize * 0.23;
      final headBase = m.cellSize * 0.11;
      final headW = m.cellSize * 0.105;
      final shaftW = m.cellSize * 0.036;
      final arrowPath = Path()
        ..moveTo(-tip, 0)
        ..lineTo(-headBase, -headW)
        ..lineTo(-headBase, -shaftW)
        ..lineTo(headBase, -shaftW)
        ..lineTo(headBase, -headW)
        ..lineTo(tip, 0)
        ..lineTo(headBase, headW)
        ..lineTo(headBase, shaftW)
        ..lineTo(-headBase, shaftW)
        ..lineTo(-headBase, headW)
        ..close();
      canvas.drawPath(
        arrowPath.shift(const Offset(0, 1.5)),
        Paint()..color = const Color(0x660F172A),
      );
      canvas.drawPath(
        arrowPath,
        Paint()
          ..color = const Color(0x880F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = m.cellSize * 0.045
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        arrowPath,
        Paint()..color = Colors.white.withValues(alpha: 0.96 * scaleAlpha),
      );
      canvas.restore();
    }

    if (block.isFrozen) {
      canvas.drawPath(
        bodyPath,
        Paint()..color = const Color(0x88D8F3FF),
      );
      canvas.drawPath(
        bodyPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xCCE0F7FF),
      );
      canvas.drawCircle(
        anchor,
        m.cellSize * 0.24,
        Paint()..color = const Color(0xFF0284C7),
      );
      final freezePainter = TextPainter(
        text: TextSpan(
          text: '${block.freezeRemaining}',
          style: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: m.cellSize * 0.26,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      freezePainter.paint(
        canvas,
        anchor - Offset(freezePainter.width / 2, freezePainter.height / 2),
      );
    }

    if (j != null && j.flash > 0.01) {
      canvas.drawPath(
        bodyPath,
        Paint()..color = Colors.white.withValues(alpha: j.flash * 0.65),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}
