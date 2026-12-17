import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_theme.dart';
import '../providers/game_provider.dart';
import '../services/block_engine.dart';
import '../services/haptics.dart';
import '../widgets/board_widget.dart';

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppStateScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        scope.gameNotifier,
        scope.themeNotifier,
      ]),
      builder: (context, _) {
        final notifier = scope.gameNotifier;
        final gameState = notifier.state;
        final appTheme = scope.themeNotifier.current;
        final timeLeft = notifier.timeRemainingSeconds;

        return PopScope(
          canPop: gameState.isWon || gameState.isLost,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final shouldLeave = await _showExitDialog(context, appTheme);
            if (shouldLeave && context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Stack(
          children: [
            Scaffold(
              backgroundColor: appTheme.background,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                foregroundColor: appTheme.appBarFg,
                elevation: 0,
                scrolledUnderElevation: 0,
                centerTitle: true,
                leading: IconButton(
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: appTheme.appBarFg,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: notifier.isRandom
                        ? (notifier.difficulty?.color.withValues(alpha: 0.15) ??
                            appTheme.surfaceVariant)
                        : appTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    notifier.isRandom
                        ? 'RANDOM • ${notifier.difficulty?.label.toUpperCase() ?? "PUZZLE"}'
                        : 'LEVEL ${gameState.level.levelNumber}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 1.0,
                      color: notifier.isRandom
                          ? (notifier.difficulty?.darkColor ??
                              appTheme.textPrimary)
                          : appTheme.textPrimary,
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Restart',
                    icon: Icon(
                      Icons.replay_rounded,
                      color: appTheme.textMuted,
                      size: 24,
                    ),
                    onPressed: () {
                      Haptics.select();
                      notifier.restartCurrentLevel();
                    },
                  ),
                ],
              ),
              body: Container(
                color: appTheme.background,
                child: SafeArea(
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      _buildHudBar(gameState, timeLeft, appTheme),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Center(
                            child: BoardWidget(
                              state: gameState,
                              theme: appTheme,
                              onMove: notifier.onMove,
                            ),
                          ),
                        ),
                      ),
                      if (gameState.isWon)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          builder: (context, t, child) {
                            return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - t) * 16),
                                child: child,
                              ),
                            );
                          },
                          child: _buildWinBanner(
                            context: context,
                            title: 'WELL DONE!',
                            buttonText:
                                notifier.isRandom ? 'NEW PUZZLE' : 'NEXT LEVEL',
                            appTheme: appTheme,
                            onPressed: notifier.nextLevel,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
            if (timeLeft != null &&
                timeLeft <= 10 &&
                timeLeft > 0 &&
                !gameState.isWon &&
                !gameState.isLost)
              Positioned.fill(
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(timeLeft),
                    tween: Tween(begin: 1.0, end: 0.0),
                    duration: const Duration(milliseconds: 550),
                    curve: Curves.easeOut,
                    builder: (context, t, _) {
                      return Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFFEF4444).withValues(
                              alpha: 0.14 + t * 0.24,
                            ),
                            width: 4 + t * 4,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (gameState.isLost)
              _buildEndOverlay(
                context: context,
                title: gameState.timedOut ? 'TIME UP!' : 'OUT OF MOVES!',
                subtitle: gameState.timedOut
                    ? 'You ran out of time'
                    : 'No more moves remaining',
                buttonText: 'TRY AGAIN',
                isWin: false,
                appTheme: appTheme,
                onPressed: notifier.restartCurrentLevel,
              ),
          ],
          ),
        );
      },
    );
  }

  Widget _buildHudBar(
    GameState state,
    int? timeLeft,
    AppThemeData appTheme,
  ) {
    if (timeLeft == null) return const SizedBox.shrink();

    final isLow = timeLeft <= 15;
    final isUrgent = timeLeft <= 10 && timeLeft > 0;
    final color = isLow ? const Color(0xFFEF4444) : appTheme.textPrimary;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      decoration: BoxDecoration(
        color: isLow
            ? const Color(0xFFEF4444).withValues(alpha: isUrgent ? 0.2 : 0.12)
            : appTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLow ? const Color(0xFFEF4444) : appTheme.border,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_rounded, size: 20, color: color),
          const SizedBox(width: 8),
          Text(
            _formatTime(timeLeft),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
    if (!isUrgent || state.isWon || state.isLost) {
      return Center(child: pill);
    }
    return Center(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(timeLeft),
        tween: Tween(begin: 1.09, end: 1.0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: pill,
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required Color backgroundColor,
    required VoidCallback onPressed,
    double height = 48,
    double radius = 14,
  }) {
    return ElevatedButton(
      onPressed: () {
        Haptics.select();
        onPressed();
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: Colors.white,
        minimumSize: Size.fromHeight(height),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        elevation: 2,
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildWinBanner({
    required BuildContext context,
    required String title,
    required String buttonText,
    required VoidCallback onPressed,
    required AppThemeData appTheme,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: appTheme.textPrimary,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),
          _actionButton(
            label: buttonText,
            backgroundColor: appTheme.playBg,
            onPressed: onPressed,
          ),
          const SizedBox(height: 8),
          _actionButton(
            label: 'HOME',
            backgroundColor: appTheme.randomBg,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 8),
          _actionButton(
            label: 'BUY ME A COFFEE',
            backgroundColor: appTheme.levelsBg,
            onPressed: () {
              launchUrl(
                Uri.parse('https://ko-fi.com/sidhant947'),
                mode: LaunchMode.externalApplication,
              );
            },
          ),
        ],
      ),
    );
  }

  Future<bool> _showExitDialog(
    BuildContext context,
    AppThemeData appTheme,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: appTheme.dialogBg,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'LEAVE GAME?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                    color: appTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your current progress will be lost.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: appTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 22),
                _actionButton(
                  label: 'STAY',
                  backgroundColor: appTheme.playBg,
                  onPressed: () => Navigator.of(ctx).pop(false),
                  height: 50,
                  radius: 16,
                ),
                const SizedBox(height: 10),
                _actionButton(
                  label: 'LEAVE',
                  backgroundColor: const Color(0xFFEF4444),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  height: 50,
                  radius: 16,
                ),
              ],
            ),
          ),
        );
      },
    );
    return result ?? false;
  }

  Widget _buildEndOverlay({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String buttonText,
    required bool isWin,
    required VoidCallback onPressed,
    required AppThemeData appTheme,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        color: Colors.black.withValues(alpha: 0.65),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: appTheme.dialogBg,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isWin) ...[
                  const Icon(
                    Icons.sentiment_dissatisfied_rounded,
                    color: Color(0xFFEF4444),
                    size: 64,
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: isWin
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: appTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                _actionButton(
                  label: buttonText,
                  backgroundColor: isWin
                      ? appTheme.playBg
                      : const Color(0xFFEF4444),
                  onPressed: onPressed,
                  height: 52,
                  radius: 16,
                ),
                const SizedBox(height: 12),
                _actionButton(
                  label: 'HOME',
                  backgroundColor: appTheme.randomBg,
                  onPressed: () => Navigator.of(context).maybePop(),
                  height: 52,
                  radius: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
