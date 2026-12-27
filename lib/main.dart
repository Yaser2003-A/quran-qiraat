import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/cloud_auth.dart';
import 'data/cloud_sync.dart';
import 'data/drive_file.dart';
import 'data/google_config.dart';
import 'data/mushaf_book.dart';
import 'data/mushaf_data.dart';
import 'data/page_fonts.dart';
import 'data/riwaya.dart';
import 'data/riwaya_store.dart';
import 'data/settings.dart';
import 'data/stable_insets.dart';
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
  final marks = WordMarks(prefs);
  runApp(
    QiraatApp(
      store: store,
      settings: settings,
      marks: marks,
      cloud: googleSignInAvailable
          ? connectCloud(
              store: store,
              settings: settings,
              marks: marks,
              auth: GoogleCloudAuth(),
              drive: DriveFile(),
            )
          : null,
    ),
  );
}

/// يربط بيانات القارئ بحسابه: كل تغيير يُحفظ فيه، وما يُستعاد منه تعيد
/// الشاشات قراءته.
CloudSync connectCloud({
  required RiwayaStore store,
  required AppSettings settings,
  required WordMarks marks,
  required CloudAuth auth,
  required DriveFile drive,
}) {
  final cloud = CloudSync(
    prefs: store.prefs,
    auth: auth,
    drive: drive,
    onRestored: () {
      settings.reload();
      marks.reload();
      store.reload();
    },
  );
  store
    ..onMemoryChanged = cloud.localChanged
    ..addListener(cloud.localChanged);
  settings.addListener(cloud.localChanged);
  marks.addListener(cloud.localChanged);
  return cloud..start();
}

class QiraatApp extends StatelessWidget {
  const QiraatApp({
    super.key,
    required this.store,
    required this.settings,
    required this.marks,
    this.cloud,
  });

  final RiwayaStore store;
  final AppSettings settings;
  final WordMarks marks;

  /// حساب القارئ، أو null إن لم يكن الدخول مهيأً في هذه النسخة.
  final CloudSync? cloud;

  @override
  Widget build(BuildContext context) {
    return CloudScope(cloud: cloud, child: _scopes());
  }

  Widget _scopes() {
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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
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

  /// null حتى تُقرأ من أندرويد، وفي المنصات الأخرى.
  StableInsets? _insets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.restored.addListener(_onRestored);
    _applySystemBars();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readInsets();
  }

  /// تدوير الشاشة أو تغيير نوع التنقل (أزرار أو إيماءات) يغيّر الهوامش.
  @override
  void didChangeMetrics() => _readInsets();

  Future<void> _readInsets() async {
    final insets = await StableInsets.read(View.of(context).devicePixelRatio);
    if (mounted && insets != null && insets != _insets) {
      setState(() => _insets = insets);
    }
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

  /// استُعيدت بيانات القارئ من حسابه: ينتقل المصحف إلى موضعه المحفوظ.
  void _onRestored() {
    final id = _store.current;
    if (_pages == null || id == null) return;
    final old = _pages!;
    final otherRiwaya = id != _riwaya;
    setState(() {
      _wordFocus.value = null;
      _returnPage = null;
      // رواية أخرى: يُنشأ لها متحكم جديد يفتح على موضعها المستعاد.
      if (otherRiwaya) _pages = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (otherRiwaya) return old.dispose();
      if (!mounted || !identical(_pages, old)) return;
      final page = _store.progressFor(id).lastPage;
      if (page != null && page != _currentPage && old.hasClients) {
        old.jumpToPage(page - 1);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.restored.removeListener(_onRestored);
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
    final media = MediaQuery.of(context);
    final cutout = _insets?.cutout ?? media.viewPadding;
    final bars = _insets?.bars ?? media.viewPadding;
    final navShown = _tab != 0 || _barsVisible;

    // الفهرس والإعدادات ينتهيان فوق الشريط السفلي، أو فوق لوحة المفاتيح.
    Widget aboveNav(Widget child) => Padding(
      padding: EdgeInsets.only(
        bottom: math.max(
          media.viewInsets.bottom,
          bars.bottom + FloatingNav.height,
        ),
      ),
      child: MediaQuery(
        data: media.copyWith(
          padding: bars.copyWith(bottom: 0),
          viewPadding: bars.copyWith(bottom: 0),
          viewInsets: EdgeInsets.zero,
        ),
        child: child,
      ),
    );

    return Scaffold(
      // صفحة المصحف تملأ الشاشة دائمًا، حتى وهي خلف شاشة أخرى: لا يغيّر
      // أبعادها الشريط السفلي ولا أشرطة النظام ولا لوحة المفاتيح.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                MediaQuery(
                  data: media.copyWith(
                    padding: cutout,
                    viewPadding: cutout,
                    viewInsets: EdgeInsets.zero,
                  ),
                  child: readingTab,
                ),
                aboveNav(indexTab),
                aboveNav(SettingsScreen(settings: widget.settings)),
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
              bottom: _barsVisible
                  ? bars.bottom + FloatingNav.height + 8
                  : cutout.bottom + 2,
              child: Center(
                child: ReturnButton(
                  page: returnPage,
                  onReturn: () => _openPage(returnPage),
                  onDismiss: _clearReturn,
                ),
              ),
            ),
          // شريط واحد لكل الشاشات في موضع واحد: ثابت في الفهرس والإعدادات،
          // ويظهر ويختفي فوق المصحف دون أن يقتطع من مساحة الصفحة.
          Positioned(
            left: bars.left,
            right: bars.right,
            bottom: bars.bottom,
            child: IgnorePointer(
              ignoring: !navShown,
              child: AnimatedOpacity(
                opacity: navShown ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: AnimatedSlide(
                  offset: navShown ? Offset.zero : const Offset(0, 0.4),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: FloatingNav(selected: _tab, onSelect: _setTab),
                ),
              ),
            ),
          ),
        ],
      ),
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

/// شريط التنقل: مستدير وصغير، يطفو فوق أسفل الشاشة. موضعه فوق شريط النظام
/// يحدده من يعرضه.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final int selected;
  final ValueChanged<int> onSelect;

  static const _barHeight = 60.0;
  static const _bottomGap = 14.0;

  /// ما يشغله الشريط من أسفل الشاشة مع الفراغ تحته.
  static const height = _barHeight + _bottomGap;

  static const _items = [
    (Icons.menu_book, 'المصحف'),
    (Icons.format_list_bulleted, 'الفهرس'),
    (Icons.settings_outlined, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 40, _bottomGap),
      child: Material(
        color: c.surface,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: _barHeight,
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
                            color: i == selected ? AppColors.primary : c.muted,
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
    );
  }
}
