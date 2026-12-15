import 'package:material_ui/material_ui.dart';

import 'data/mushaf_data.dart';
import 'data/page_fonts.dart';
import 'data/reading_progress.dart';
import 'data/settings.dart';
import 'theme.dart';
import 'ui/index_screen.dart';
import 'ui/mushaf_screen.dart';
import 'ui/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final results = await Future.wait([
    MushafRepository.load(),
    ReadingProgress.load(),
    AppSettings.load(),
  ]);
  runApp(QiraatApp(
    repo: results[0] as MushafRepository,
    progress: results[1] as ReadingProgress,
    settings: results[2] as AppSettings,
    fonts: PageFonts(),
  ));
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
        home: HomeShell(
            repo: repo, progress: progress, settings: settings, fonts: fonts),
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
  late final PageController _pages =
      PageController(initialPage: (widget.progress.lastPage ?? 1) - 1);
  int _tab = 0;

  void _openPage(int page) {
    setState(() => _tab = 0);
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
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        MushafScreen(
          repo: widget.repo,
          fonts: widget.fonts,
          progress: widget.progress,
          controller: _pages,
        ),
        IndexScreen(
          repo: widget.repo,
          progress: widget.progress,
          onOpenPage: _openPage,
        ),
        SettingsScreen(settings: widget.settings),
      ]),
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'المصحف'),
          NavigationDestination(
              icon: Icon(Icons.format_list_bulleted), label: 'الفهرس'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'الإعدادات'),
        ],
      ),
    );
  }
}
