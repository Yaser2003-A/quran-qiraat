import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/mushaf_data.dart';
import 'data/page_fonts.dart';
import 'data/reading_progress.dart';
import 'data/settings.dart';
import 'theme.dart';
import 'ui/index_screen.dart';
import 'ui/mushaf_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final results = await Future.wait([
    MushafRepository.load(),
    ReadingProgress.load(),
    AppSettings.load(),
  ]);
  runApp(
    QiraatApp(
      repo: results[0] as MushafRepository,
      progress: results[1] as ReadingProgress,
      settings: results[2] as AppSettings,
      fonts: PageFonts(),
    ),
  );
}

class QiraatApp extends StatelessWidget {
  const QiraatApp({
    super.key,
    required this.repo,
    required this.progress,
    required this.settings,
    required this.fonts,
  });

  final MushafRepository repo;
  final ReadingProgress progress;
  final AppSettings settings;
  final PageFonts fonts;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        title: 'القراءات العشر',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: settings.themeMode,
        home: StartupGate(
          fonts: fonts,
          home: HomeShell(
            repo: repo,
            progress: progress,
            settings: settings,
            fonts: fonts,
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repo,
    required this.progress,
    required this.settings,
    required this.fonts,
  });

  final MushafRepository repo;
  final ReadingProgress progress;
  final AppSettings settings;
  final PageFonts fonts;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final PageController _pages = PageController(
    initialPage: (widget.progress.lastPage ?? 1) - 1,
  );
  int _tab = 0;

  /// في شاشة المصحف يختفي الشريط السفلي وأشرطة النظام لتتسع الصفحة،
  /// وتظهر بلمسة على الصفحة.
  bool _barsVisible = false;

  @override
  void initState() {
    super.initState();
    _applySystemBars();
  }

  bool get _immersive => _tab == 0 && !_barsVisible;

  void _applySystemBars() {
    SystemChrome.setEnabledSystemUIMode(
      _immersive ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  void _setTab(int i) {
    setState(() {
      _tab = i;
      _barsVisible = false;
    });
    _applySystemBars();
  }

  void _toggleBars() {
    setState(() => _barsVisible = !_barsVisible);
    _applySystemBars();
  }

  void _hideBars() {
    if (!_barsVisible) return;
    setState(() => _barsVisible = false);
    _applySystemBars();
  }

  void _openPage(int page) {
    _setTab(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pages.hasClients) _pages.jumpToPage(page - 1);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavigationBar(
      height: 64,
      selectedIndex: _tab,
      onDestinationSelected: _setTab,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          selectedIcon: Icon(Icons.menu_book),
          label: 'المصحف',
        ),
        NavigationDestination(
          icon: Icon(Icons.format_list_bulleted),
          label: 'الفهرس',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'الإعدادات',
        ),
      ],
    );
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                MushafScreen(
                  repo: widget.repo,
                  fonts: widget.fonts,
                  progress: widget.progress,
                  controller: _pages,
                  onTap: _toggleBars,
                  onPageChanged: _hideBars,
                ),
                IndexScreen(
                  repo: widget.repo,
                  progress: widget.progress,
                  onOpenPage: _openPage,
                ),
                SettingsScreen(settings: widget.settings),
              ],
            ),
          ),
          // فوق المصحف يطفو الشريط ويختفي، ولا يقتطع من مساحة الصفحة.
          if (_tab == 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_barsVisible,
                child: AnimatedSlide(
                  offset: _barsVisible ? Offset.zero : const Offset(0, 1),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: nav,
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _tab == 0 ? null : nav,
    );
  }
}
