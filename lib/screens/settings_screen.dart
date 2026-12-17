import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_theme.dart';
import '../providers/game_provider.dart';
import '../services/haptics.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _hapticEnabled;
  late bool _soundEnabled;
  late bool _timerEnabled;

  @override
  void initState() {
    super.initState();
    _hapticEnabled = StorageService.getHapticEnabled();
    _soundEnabled = StorageService.getSoundEnabled();
    _timerEnabled = StorageService.getTimerEnabled();
  }

  Widget _buildLinkButton({
    required IconData icon,
    required String label,
    required String url,
    required AppThemeData currentTheme,
  }) {
    return GestureDetector(
      onTap: () {
        Haptics.select();
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      },
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: currentTheme.border.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: currentTheme.textPrimary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: currentTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.open_in_new_rounded,
              color: currentTheme.textMuted,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppStateScope.of(context);
    return ListenableBuilder(
      listenable: scope.themeNotifier,
      builder: (context, _) {
        final currentTheme = scope.themeNotifier.current;

    return Scaffold(
      backgroundColor: currentTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: currentTheme.appBarFg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'SETTINGS',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: currentTheme.appBarFg,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          children: [
            _buildLinkButton(
              icon: Icons.favorite_rounded,
              label: 'Become a Backer',
              url: 'https://ko-fi.com/sidhant947/tiers',
              currentTheme: currentTheme,
            ),
            const SizedBox(height: 12),
            _buildLinkButton(
              icon: Icons.alternate_email_rounded,
              label: 'Follow on Mastodon',
              url: 'https://mastodon.social/@sidhant947',
              currentTheme: currentTheme,
            ),
            const SizedBox(height: 12),
            _buildLinkButton(
              icon: Icons.mail_outline_rounded,
              label: 'Contact Email',
              url: 'mailto:sidhant947@proton.me',
              currentTheme: currentTheme,
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                'GENERAL',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: currentTheme.textMuted,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: currentTheme.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: currentTheme.border.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    offset: const Offset(0, 3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    title: Text(
                      'Haptic Feedback',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: currentTheme.textPrimary,
                      ),
                    ),
                    value: _hapticEnabled,
                    activeThumbColor: currentTheme.switchActiveColor,
                    onChanged: (value) {
                      setState(() => _hapticEnabled = value);
                      StorageService.setHapticEnabled(value);
                    },
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: currentTheme.border.withValues(alpha: 0.35),
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    title: Text(
                      'Sound Effects',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: currentTheme.textPrimary,
                      ),
                    ),
                    value: _soundEnabled,
                    activeThumbColor: currentTheme.switchActiveColor,
                    onChanged: (value) {
                      setState(() => _soundEnabled = value);
                      StorageService.setSoundEnabled(value);
                    },
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: currentTheme.border.withValues(alpha: 0.35),
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    title: Text(
                      'Game Timer',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: currentTheme.textPrimary,
                      ),
                    ),
                    value: _timerEnabled,
                    activeThumbColor: currentTheme.switchActiveColor,
                    onChanged: (value) {
                      setState(() => _timerEnabled = value);
                      StorageService.setTimerEnabled(value);
                    },
                  ),
                ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                'THEME',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: currentTheme.textMuted,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: currentTheme.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: currentTheme.border.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    offset: const Offset(0, 3),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                children: AppThemes.all.map((theme) {
                  final isSelected = theme.id == currentTheme.id;
                  final isLast = theme.id == AppThemes.all.last.id;
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 2,
                        ),
                        title: Text(
                          theme.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: currentTheme.textPrimary,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_rounded,
                                color: currentTheme.switchActiveColor,
                                size: 24,
                              )
                            : null,
                        onTap: () {
                          Haptics.select();
                          scope.themeNotifier.setTheme(theme.id);
                        },
                      ),
                      if (!isLast)
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 20,
                          endIndent: 20,
                          color: currentTheme.border.withValues(alpha: 0.2),
                        ),
                    ],
                  );
                }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
      },
    );
  }
}
