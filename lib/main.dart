import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'providers/game_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/home_screen.dart';
import 'services/sound_service.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.init();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const BrixyApp());
}

class BrixyApp extends StatefulWidget {
  const BrixyApp({super.key});

  @override
  State<BrixyApp> createState() => _BrixyAppState();
}

class _BrixyAppState extends State<BrixyApp> {
  final ThemeNotifier _themeNotifier = ThemeNotifier();
  final GameNotifier _gameNotifier = GameNotifier();

  @override
  void dispose() {
    _themeNotifier.dispose();
    _gameNotifier.dispose();
    SoundService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      themeNotifier: _themeNotifier,
      gameNotifier: _gameNotifier,
      child: ListenableBuilder(
        listenable: _themeNotifier,
        builder: (context, _) {
          return MaterialApp(
            title: 'Brixy',
            debugShowCheckedModeBanner: false,
            theme: _themeNotifier.current.toMaterialTheme(),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
