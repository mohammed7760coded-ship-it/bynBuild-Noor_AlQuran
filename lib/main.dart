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
import 'prayer_times.dart';
import 'quran_page.dart';
import 'splash.dart';
import 'tasbih.dart';

late final SharedPreferences prefs;

const kDeep = Color(0xFF06251F);
const kGreen = Color(0xFF0F5C4C);
const kGold = Color(0xFFE8C66A);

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

  ThemeData _theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kGreen, brightness: b),
        appBarTheme: const AppBarTheme(
          backgroundColor: kDeep,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        cardTheme: const CardThemeData(
          margin: EdgeInsets.symmetric(vertical: 4, horizontal: 0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: kGold,
          unselectedLabelColor: Colors.white70,
          indicatorColor: kGold,
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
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
