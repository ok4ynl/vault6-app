import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'i18n.dart';
import 'state.dart';
import 'sync_service.dart';
import 'watch_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final deviceLang = PlatformDispatcher.instance.locale.languageCode;
  final detected = I18n.supported.contains(deviceLang) ? deviceLang : 'en';
  I18n.lang = preferences.getString('lang') ?? detected;
  I18n.currency = preferences.getString('currency') ?? (I18n.lang == 'tr' ? '₺' : '\$');
  I18n.privacy = preferences.getBool('privacy') ?? false;
  final state = AppState(preferences: preferences);
  FirestoreSync.instance.init(state);
  runApp(BudgetApp(state: state));
}

class BudgetApp extends StatefulWidget {
  const BudgetApp({required this.state, super.key});

  final AppState state;

  @override
  State<BudgetApp> createState() => _BudgetAppState();
}

class _BudgetAppState extends State<BudgetApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() => _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF10B981), brightness: brightness);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFF10B981),
        foregroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 0.2),
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 2 : 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vault6',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      home: StreamBuilder<void>(
        stream: FirestoreSync.instance.changes,
        builder: (context, _) => _Root(state: widget.state, isDark: _themeMode == ThemeMode.dark, onToggleTheme: _toggleTheme),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root({required this.state, required this.isDark, required this.onToggleTheme});

  final AppState state;
  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).size.width < 300) {
      return WatchPage(state: state);
    }
    return AppShell(state: state, isDark: isDark, onToggleTheme: onToggleTheme);
  }
}
