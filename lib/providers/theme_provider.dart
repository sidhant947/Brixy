import 'package:material_ui/material_ui.dart';
import '../models/app_theme.dart';
import '../services/storage_service.dart';

class ThemeNotifier extends ChangeNotifier with WidgetsBindingObserver {
  late AppThemeId _selectedId;
  late AppThemeData _current;

  ThemeNotifier() {
    WidgetsBinding.instance.addObserver(this);
    final savedName = StorageService.getThemeId();
    _selectedId = AppThemeId.values.firstWhere(
      (e) => e.name == savedName,
      orElse: () => AppThemeId.system,
    );
    _current = AppThemes.resolve(_selectedId);
  }

  AppThemeData get current => _current;
  AppThemeId get selectedId => _selectedId;

  @override
  void didChangePlatformBrightness() {
    if (_selectedId == AppThemeId.system) {
      _current = AppThemes.resolve(_selectedId);
      notifyListeners();
    }
  }

  void setTheme(AppThemeId id) {
    _selectedId = id;
    StorageService.setThemeId(id.name);
    _current = AppThemes.resolve(_selectedId);
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
