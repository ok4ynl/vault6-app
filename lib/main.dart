import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'i18n.dart';
import 'pin_lock.dart';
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

class _BudgetAppState extends State<BudgetApp> with WidgetsBindingObserver {
  ThemeMode _themeMode = ThemeMode.system;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locked = hasAppPin(widget.state.preferences);
    final savedTheme = widget.state.preferences.getString('theme');
    if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Arka plandan geri dönüldüğünde PIN varsa yeniden kilitle.
    if (state == AppLifecycleState.resumed && hasAppPin(widget.state.preferences)) {
      setState(() => _locked = true);
    }
  }

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
      widget.state.preferences.setString('theme', _themeMode == ThemeMode.dark ? 'dark' : 'light');
    });
  }

  bool _isDark(BuildContext context) {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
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

  Widget _buildHome() {
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Builder(
        builder: (context) {
          final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
          return Column(children: [
            Expanded(
              child: StreamBuilder<void>(
                stream: FirestoreSync.instance.changes,
                builder: (context, _) => _Root(state: widget.state, isDark: _isDark(context), onToggleTheme: _toggleTheme),
              ),
            ),
            if (keyboardOpen) const _KeyboardDoneBar(),
          ]);
        },
      ),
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
      home: _locked
          ? PinLockScreen(state: widget.state, onUnlocked: () => setState(() => _locked = false))
          : _buildHome(),
    );
  }
}

/// iOS'ta sayısal klavye açıkken klavyenin hemen üstünde görünen 'Bitti' çubuğu.
class _KeyboardDoneBar extends StatelessWidget {
  const _KeyboardDoneBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 8),
      child: TextButton(
        onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Text(
          I18n.t('Bitti', 'Done', 'Fertig', 'Listo', 'OK', 'OK'),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary),
        ),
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
