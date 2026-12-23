import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/mushaf_book.dart';
import 'data/mushaf_data.dart';
import 'data/page_fonts.dart';
import 'data/riwaya.dart';
import 'data/riwaya_store.dart';
import 'data/settings.dart';
import 'data/word_marks.dart';
import 'theme.dart';
import 'ui/index_screen.dart';
import 'ui/mushaf_screen.dart';
import 'ui/return_button.dart';
import 'ui/riwaya_sheet.dart';
import 'ui/settings_screen.dart';
import 'ui/startup.dart';
import 'ui/word_focus.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final repo = await MushafRepository.load();
  final store = RiwayaStore(
    prefs: prefs,
    hafsRepo: repo,
    hafsFonts: PageFonts(),
  );
  final settings = AppSettings(prefs);
  settings.applyKeepScreenOn().ignore();
  runApp(QiraatApp(store: store, settings: settings, marks: WordMarks(prefs)));
}

class QiraatApp extends StatelessWidget {
  const QiraatApp({
    super.key,
    required this.store,
    required this.settings,
    required this.marks,
  });

  final RiwayaStore store;
  final AppSettings settings;
  final WordMarks marks;

  @override
  Widget build(BuildContext context) {
    return RiwayaScope(
      store: store,
      child: SettingsScope(
        settings: settings,
        child: WordMarksScope(
          marks: marks,
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => MaterialApp(
              title: 'مصحف القراءات',
              debugShowCheckedModeBanner: false,
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: buildTheme(Brightness.light),
              darkTheme: buildTheme(Brightness.dark),
              themeMode: settings.themeMode,
              home: StartupGate(
                store: store,
                home: HomeShell(store: store, settings: settings),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store, required this.settings});

  final RiwayaStore store;
  final AppSettings settings;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  /// في شاشة المصحف يختفي الشريط السفلي وأشرطة النظام لتتسع الصفحة،
  /// وتظهر بلمسة على الصفحة.
  bool _barsVisible = false;

  /// الرواية المعروضة ومتحكم صفحاتها. يُنشأ متحكم جديد عند تغيير الرواية
  /// يفتح على الصفحة نفسها، أو على آخر صفحة قرأها فيها إن كانت ذاكرة كل
  /// رواية منفصلة.
  RiwayaId? _riwaya;
  PageController? _pages;

  /// الكلمة التي فُتحت صفحتها من البحث، تبقى مظللة حتى يغادر القارئ الصفحة.
  final _wordFocus = ValueNotifier<WordFocus?>(null);

  /// الصفحة التي كان يقرؤها قبل أن يفتح نتيجة بحث، ليعود إليها بزر.
  int? _returnPage;

  @override
  void initState() {
    super.initState();
    _applySystemBars();
  }

  RiwayaStore get _store => widget.store;

  /// شريط حالة الجوال يبقى مخفيًا في المصحف حتى عند ظهور الشريط السفلي، لأن
  /// ظهوره يغيّر المساحة المتاحة فتتحرك الصفحة. الشريط السفلي يطفو فوقها.
  bool get _immersive => _tab == 0;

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

  void _toggleBars() => setState(() => _barsVisible = !_barsVisible);

  int get _currentPage {
    final pages = _pages!;
    final index = pages.hasClients ? pages.page : null;
    return (index ?? pages.initialPage.toDouble()).round() + 1;
  }

  void _onPageChanged() {
    final page = _currentPage;
    if (_wordFocus.value?.page != page) _wordFocus.value = null;
    if (_returnPage == page) _clearReturn(); // عاد إليها بالتقليب
    _hideBars();
  }

  void _openWord(int page, Set<String> locations) {
    // من فتح نتيجة ثم أخرى يعود إلى صفحة قراءته، لا إلى النتيجة الأولى.
    final from = _returnPage ?? _currentPage;
    _openPage(page);
    _wordFocus.value = WordFocus(page, locations);
    setState(() => _returnPage = from == page ? null : from);
  }

  void _clearReturn() => setState(() => _returnPage = null);

  void _hideBars() {
    if (_barsVisible) setState(() => _barsVisible = false);
  }

  void _openPage(int page) {
    _wordFocus.value = null;
    _returnPage = null;
    _setTab(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pages?.hasClients ?? false) _pages!.jumpToPage(page - 1);
    });
  }

  PageController _controllerFor(RiwayaId id) {
    if (_riwaya != id || _pages == null) {
      _riwaya = id;
      // الذاكرة المشتركة: تغيير الرواية يُبقي القارئ في صفحته.
      final old = _pages;
      final here = !_store.separateProgress && (old?.hasClients ?? false)
          ? _currentPage
          : null;
      final last = here ?? _store.progressFor(id).lastPage ?? 1;
      old?.dispose();
      _pages = PageController(initialPage: last - 1);
    }
    return _pages!;
  }

  @override
  void dispose() {
    _pages?.dispose();
    _wordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final id = _store.current ?? RiwayaId.hafs;
        return FutureBuilder<MushafBook>(
          // المستقبل محفوظ في المخزن، فلا يُعاد فتح المصحف عند كل بناء.
          future: _store.book(id),
          builder: (context, snap) => _scaffold(id, snap),
        );
      },
    );
  }

  Widget _scaffold(RiwayaId id, AsyncSnapshot<MushafBook> snap) {
    final book = snap.data?.info.id == id ? snap.data : null;
    final progress = _store.progressFor(id);
    Widget readingTab;
    Widget indexTab;
    if (book != null) {
      readingTab = WordFocusScope(
        focus: _wordFocus,
        child: MushafScreen(
          key: ValueKey(id),
          book: book,
          progress: progress,
          controller: _controllerFor(id),
          onTap: _toggleBars,
          onPageChanged: _onPageChanged,
        ),
      );
      indexTab = IndexScreen(
        key: ValueKey(id),
        book: book,
        progress: progress,
        onOpenPage: _openPage,
        onOpenWord: _openWord,
      );
    } else {
      readingTab = indexTab = _Preparing(
        riwaya: riwayaInfo(id),
        error: snap.hasError ? snap.error : null,
        onRetry: () => setState(() {}),
      );
    }

    final returnPage = _returnPage;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      // لوحة المفاتيح لا تغيّر أبعاد صفحة المصحف.
      resizeToAvoidBottomInset: _tab != 0,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                readingTab,
                indexTab,
                SettingsScreen(settings: widget.settings),
              ],
            ),
          ),
          // في ذيل الصفحة بجانب رقمها فلا يغطي الآيات، ويرتفع فوق الشريط
          // السفلي حين يظهر.
          if (_tab == 0 && returnPage != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              left: 0,
              right: 0,
              bottom: bottomInset + (_barsVisible ? 82 : 2),
              child: Center(
                child: ReturnButton(
                  page: returnPage,
                  onReturn: () => _openPage(returnPage),
                  onDismiss: _clearReturn,
                ),
              ),
            ),
          // فوق المصحف يطفو شريط صغير مستدير ويختفي، ولا يقتطع من مساحة الصفحة.
          if (_tab == 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_barsVisible,
                child: AnimatedOpacity(
                  opacity: _barsVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: AnimatedSlide(
                    offset: _barsVisible ? Offset.zero : const Offset(0, 0.4),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    child: FloatingNav(selected: _tab, onSelect: _setTab),
                  ),
                ),
              ),
            ),
        ],
      ),
      // الشريط نفسه في كل الواجهات: يطفو فوق المصحف ويختفي، وفي الفهرس
      // والإعدادات ثابت أسفل الشاشة لا يغطي المحتوى.
      bottomNavigationBar: _tab == 0
          ? null
          : FloatingNav(selected: _tab, onSelect: _setTab),
    );
  }
}

/// يظهر أثناء فتح رواية أول مرة، حين تُرتَّب أسطر صفحاتها.
class _Preparing extends StatelessWidget {
  const _Preparing({required this.riwaya, this.error, required this.onRetry});

  final RiwayaInfo riwaya;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error == null)
              CircularProgressIndicator(color: c.gold)
            else
              Icon(Icons.error_outline, color: c.gold, size: 36),
            const SizedBox(height: 16),
            Text(
              error == null
                  ? 'نجهّز صفحات رواية ${riwaya.name}…'
                  : 'تعذّر فتح رواية ${riwaya.name}.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: c.ink),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: onRetry,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// شريط التنقل فوق صفحة المصحف: مستدير وصغير، يطفو فوق أسفل الصفحة.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final int selected;
  final ValueChanged<int> onSelect;

  static const _items = [
    (Icons.menu_book, 'المصحف'),
    (Icons.format_list_bulleted, 'الفهرس'),
    (Icons.settings_outlined, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 0, 40, 14),
        child: Material(
          color: c.surface,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: 60,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onSelect(i),
                      child: Container(
                        decoration: BoxDecoration(
                          color: i == selected
                              ? AppColors.primary.withValues(alpha: 0.12)
                              : null,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _items[i].$1,
                              size: 22,
                              color: i == selected
                                  ? AppColors.primary
                                  : c.muted,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _items[i].$2,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == selected
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: i == selected
                                    ? AppColors.primary
                                    : c.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
