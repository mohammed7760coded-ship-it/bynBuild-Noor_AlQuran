import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'azkar.dart';
import 'home.dart';
import 'notify.dart';
import 'palette.dart';
import 'prayer_times.dart';
import 'quran_page.dart';
import 'splash.dart';
import 'tasbih.dart';

late final SharedPreferences prefs;

// ألوان التطبيق الثلاثة تتبع الثيم المختار (انظر palette.dart)
Color get kDeep => paletteNotifier.value.deep;
Color get kGreen => paletteNotifier.value.green;
Color get kGold => paletteNotifier.value.gold;

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.values[(prefs.getInt('theme') ?? 0).clamp(0, ThemeMode.values.length - 1)]);
final tabTick = ValueNotifier<int>(0);

void haptic({bool strong = false}) {
  if (!(prefs.getBool('haptic') ?? true)) return;
  strong ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  try {
    // يجب أن يسبق إنشاء أي AudioPlayer (التشغيل في الخلفية وإشعار شاشة القفل)
    // استخدام أيقونة نور القرآن المخصصة بدل أيقونة فلاتر الافتراضية
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.noor.quran.audio',
      androidNotificationChannelName: 'تلاوة القرآن',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
      androidNotificationIcon: 'drawable/ic_stat_noor',
      notificationColor: kGreen,
    );
  } catch (_) {}
  try {
    await QuranAudio.I.init();
  } catch (_) {}
  runApp(const NoorApp());
  unawaited(Notify.init().then((_) => Notify.reschedule()));
}

class NoorApp extends StatelessWidget {
  const NoorApp({super.key});

  ThemeData _theme(Brightness b) {
    final p = paletteNotifier.value;
    var scheme = ColorScheme.fromSeed(seedColor: p.green, brightness: b);
    final black = p.amoled && b == Brightness.dark;
    if (black) {
      scheme = scheme.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: const Color(0xFF0A0A0A),
        surfaceContainer: const Color(0xFF101010),
        surfaceContainerHigh: const Color(0xFF161616),
        surfaceContainerHighest: const Color(0xFF1D1D1D),
      );
    }
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: black ? Colors.black : null,
      appBarTheme: AppBarTheme(
        backgroundColor: p.deep,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.gold,
        unselectedLabelColor: Colors.white70,
        indicatorColor: p.gold,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NoorPalette>(
        valueListenable: paletteNotifier,
        builder: (_, __, ___) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (_, mode, __) => MaterialApp(
          title: 'نور القرآن',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: mode,
          home: const SplashPage(),
        ),
        ),
      );
}

/// يحدّ عرض المحتوى على الشاشات الكبيرة.
class Centered extends StatelessWidget {
  const Centered({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: child,
          ),
        ),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // تجديد جدولة التنبيهات عند العودة للتطبيق (نافذة ١٤ يومًا متجددة)
    _life = AppLifecycleListener(onResume: () => unawaited(Notify.reschedule()));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _go(int i) {
    setState(() => _index = i);
    tabTick.value++;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            DashboardPage(onGo: _go),
            const QuranPage(),
            const PrayerTimesPage(),
            const AzkarPage(),
            const TasbihPage(),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _go,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
                NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'القرآن'),
                NavigationDestination(icon: Icon(Icons.mosque_outlined), selectedIcon: Icon(Icons.mosque), label: 'المواقيت'),
                NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny), label: 'الأذكار'),
                NavigationDestination(icon: Icon(Icons.touch_app_outlined), selectedIcon: Icon(Icons.touch_app), label: 'التسبيح'),
              ],
            ),
          ],
        ),
      );
}
