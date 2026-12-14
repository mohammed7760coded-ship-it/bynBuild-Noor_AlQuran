import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'main.dart';
import 'prayer_times.dart';
import 'quran_page.dart';

/// يُفعَّل تلقائيًا من خطوة البناء إذا وُجد الملف native/res/raw/adhan.mp3
const kHasAdhanSound = bool.fromEnvironment('ADHAN');

const _prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const _daysAhead = 14;

/// معرّفات قنوات جديدة (v3) لضمان تسجيل صوت الأذان وخصائص المنبّه بشكل صحيح على أندرويد
const _kAdhanChannelId = 'prayer_adhan_v3';
const _kDefaultPrayerChannelId = 'prayer_default_v3';
const _kReminderChannelId = 'reminders_v3';
const _kSalawatChannelId = 'salawat_v1';

class Notify {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get enabled => prefs.getBool('n_on') ?? false;
  static bool prayerOn(int i) => prefs.getBool('n_p$i') ?? true;
  static int get preMinutes => prefs.getInt('n_pre') ?? 0;
  static bool get morningOn => prefs.getBool('n_morning') ?? true;
  static bool get eveningOn => prefs.getBool('n_evening') ?? true;
  static bool get wirdOn => prefs.getBool('n_wird') ?? false;
  static int get wirdMinute => prefs.getInt('n_wird_min') ?? 21 * 60;
  static bool get salawatOn => prefs.getBool('n_sal') ?? false;

  /// الأوقات التي يحددها المستخدم (بالدقائق منذ منتصف الليل)، مرتبة بلا تكرار.
  static List<int> get salawatTimes {
    final raw = prefs.getStringList('n_sal_times');
    final list = raw == null ? <int>[9 * 60] : raw.map((e) => int.tryParse(e)).whereType<int>().toList();
    return list.toSet().toList()..sort();
  }

  static Future<void> setSalawatTimes(List<int> v) =>
      prefs.setStringList('n_sal_times', (v.toSet().toList()..sort()).map((e) => '$e').toList());
  static bool get kahfOn => prefs.getBool('n_kahf') ?? true;

  // ---------- مصدر صوت الأذان: external (ملف يختاره المستخدم) | builtin (مدمج) | system (نغمة النظام) ----------
  static const _bridge = MethodChannel('noor/adhan');

  /// رابط content:// للملف الصوتي المسجَّل في مكتبة الوسائط.
  static String? get externalUri => prefs.getString('adhan_uri');
  static String? get externalName => prefs.getString('adhan_name');
  static int get _externalVer => prefs.getInt('adhan_ver') ?? 0;
  static String get _externalChannelId => 'prayer_adhan_ext_$_externalVer';

  static String get soundMode {
    final m = prefs.getString('n_sound');
    if (m == 'external' && externalUri != null) return 'external';
    if (m == 'builtin' && kHasAdhanSound) return 'builtin';
    if (m == 'system') return 'system';
    // الافتراضي (ويحافظ على إعداد النسخ السابقة n_adhan)
    return (kHasAdhanSound && (prefs.getBool('n_adhan') ?? true)) ? 'builtin' : 'system';
  }

  static bool get customAdhan => soundMode != 'system';

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('ic_stat_noor')),
      );
      await _createChannels();
      _ready = true;
    } catch (_) {}
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// تسجيل قنوات الإشعارات صراحةً بصوت الأذان وخصائص المنبّه (Alarm)
  static Future<void> _createChannels() async {
    final android = _android;
    if (android == null) return;
    try {
      final ext = externalUri;
      if (ext != null) {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            _externalChannelId,
            'أذان (صوت خارجي)',
            description: 'تشغيل ملف الأذان الذي اخترته من جهازك',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            sound: UriAndroidNotificationSound(ext),
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );
      }
      if (kHasAdhanSound) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            _kAdhanChannelId,
            'أذان ومواقيت الصلاة',
            description: 'تشغيل صوت الأذان عند دخول وقت الصلاة',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            sound: RawResourceAndroidNotificationSound('adhan'),
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );
      }
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _kDefaultPrayerChannelId,
          'تنبيه مواقيت الصلاة',
          description: 'تنبيه صوتي عند دخول وقت الصلاة',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _kSalawatChannelId,
          'الصلاة على النبي ﷺ',
          description: 'تذكير صوتي متكرر بالصلاة على النبي ﷺ',
          importance: Importance.high,
          playSound: true,
        ),
      );
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _kReminderChannelId,
          'التذكيرات والأذكار',
          description: 'أذكار الصباح والمساء والورد اليومي وسورة الكهف',
          importance: Importance.high,
          playSound: true,
        ),
      );
    } catch (_) {}
  }

  /// يطلب إذن الإشعارات (أندرويد ١٣+) وإذن المنبّهات الدقيقة.
  static Future<bool> requestPermissions() async {
    await init();
    try {
      final ok = await _android?.requestNotificationsPermission() ?? true;
      await _android?.requestExactAlarmsPermission();
      return ok;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> canExactAlarms() async {
    await init();
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<int> pendingCount() async {
    await init();
    try {
      final list = await _plugin.pendingNotificationRequests();
      return list.length;
    } catch (_) {
      return 0;
    }
  }

  static NotificationDetails _prayerDetails() {
    final mode = soundMode;
    final AndroidNotificationSound? sound = switch (mode) {
      'external' => UriAndroidNotificationSound(externalUri!),
      'builtin' => const RawResourceAndroidNotificationSound('adhan'),
      _ => null,
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        switch (mode) {
          'external' => _externalChannelId,
          'builtin' => _kAdhanChannelId,
          _ => _kDefaultPrayerChannelId,
        },
        mode == 'system' ? 'تنبيه مواقيت الصلاة' : 'أذان ومواقيت الصلاة',
        channelDescription: 'تنبيه عند دخول وقت الصلاة',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        sound: sound,
      ),
    );
  }

  /// يفتح منتقي الملفات ليختار المستخدم ملف أذان (mp3/m4a/ogg/wav...) من جهازه.
  /// يعيد null عند النجاح، 'cancel' إن ألغى المستخدم، أو رسالة الخطأ.
  static Future<String?> pickExternalAdhan() async {
    await init();
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.audio, withData: false);
      if (res == null || res.files.isEmpty) return 'cancel';
      final f = res.files.single;
      final path = f.path;
      if (path == null) return 'تعذّر قراءة الملف المختار';
      if (f.size > 20 * 1024 * 1024) return 'الملف كبير جدًا (الحد الأقصى ٢٠ ميغابايت)';
      final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : 'mp3';
      final ver = _externalVer + 1;
      final uri = await _bridge.invokeMethod<String>('install', {
        'path': path,
        'name': 'noor_adhan_$ver.$ext',
        'oldUri': externalUri,
      });
      if (uri == null) return 'تعذّر تسجيل الملف في الجهاز';
      // صوت القناة لا يتغيّر بعد إنشائها، لذا نستخدم قناة جديدة لكل ملف
      try {
        await _android?.deleteNotificationChannel(_externalChannelId);
      } catch (_) {}
      await prefs.setInt('adhan_ver', ver);
      await prefs.setString('adhan_uri', uri);
      await prefs.setString('adhan_name', f.name);
      await prefs.setString('n_sound', 'external');
      await _createChannels();
      await reschedule();
      return null;
    } on PlatformException catch (e) {
      return e.message ?? 'تعذّر إضافة الصوت';
    } on MissingPluginException {
      return 'هذه الميزة متاحة على أندرويد فقط';
    } catch (_) {
      return 'تعذّر إضافة الصوت';
    }
  }

  /// يحذف صوت الأذان الخارجي ويعود للأذان المدمج أو نغمة النظام.
  static Future<void> removeExternalAdhan() async {
    await init();
    try {
      await _bridge.invokeMethod('remove', {'uri': externalUri});
    } catch (_) {}
    try {
      await _android?.deleteNotificationChannel(_externalChannelId);
    } catch (_) {}
    await prefs.remove('adhan_uri');
    await prefs.remove('adhan_name');
    await prefs.setString('n_sound', kHasAdhanSound ? 'builtin' : 'system');
    await reschedule();
  }

  static Future<void> setSoundMode(String mode) async {
    await prefs.setString('n_sound', mode);
    await reschedule();
  }

  static const NotificationDetails _softDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kReminderChannelId,
      'التذكيرات والأذكار',
      channelDescription: 'أذكار الصباح والمساء والورد اليومي',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    ),
  );

  static const NotificationDetails _salawatDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kSalawatChannelId,
      'الصلاة على النبي ﷺ',
      channelDescription: 'تذكير صوتي متكرر بالصلاة على النبي ﷺ',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    ),
  );

  /// تذكير بالصلاة على النبي ﷺ في الأوقات التي يحددها المستخدم فقط (مرة في كل وقت يوميًا).
  /// كل موعد يتكرر يوميًا من تلقاء نفسه (matchDateTimeComponents) فلا يتوقف إن لم تفتح التطبيق.
  static Future<void> _scheduleSalawat() async {
    if (!salawatOn) return;
    final canExact = await _android?.canScheduleExactNotifications() ?? false;
    final mode = canExact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now().add(const Duration(seconds: 5));
    final midnight = DateTime(now.year, now.month, now.day);
    var k = 0;
    for (final m in salawatTimes.take(24)) {
      var t = midnight.add(Duration(minutes: m));
      if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        5000 + k++,
        'اللهم صلِّ وسلِّم على نبينا محمد ﷺ',
        'قال ﷺ: «من صلّى عليَّ صلاةً صلّى اللهُ عليه بها عشرًا»',
        tz.TZDateTime.from(t.toUtc(), tz.UTC),
        _salawatDetails,
        androidScheduleMode: mode,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  static Future<void> showSalawatTest() async {
    await init();
    try {
      await _plugin.show(
        999997,
        'اللهم صلِّ وسلِّم على نبينا محمد ﷺ',
        'قال ﷺ: «من صلّى عليَّ صلاةً صلّى اللهُ عليه بها عشرًا»',
        _salawatDetails,
      );
    } catch (_) {}
  }

  static Future<void> _at(
    int id,
    DateTime when,
    String title,
    String body,
    NotificationDetails details,
    AndroidScheduleMode mode, {
    double? cityTzHours,
  }) {
    final DateTime utcWhen;
    if (cityTzHours != null) {
      final deviceTzHours = when.timeZoneOffset.inMinutes / 60.0;
      final diffMin = ((deviceTzHours - cityTzHours) * 60).round();
      utcWhen = when.add(Duration(minutes: diffMin)).toUtc();
    } else {
      utcWhen = when.toUtc();
    }
    final scheduledUtc = tz.TZDateTime.from(utcWhen, tz.UTC);
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledUtc,
      details,
      androidScheduleMode: mode,
    );
  }

  /// يجدول تنبيهات الأيام القادمة. يُستدعى عند فتح التطبيق وعند تغيير أي إعداد أو الموقع.
  static Future<void> reschedule() async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      try {
        await _scheduleSalawat();
      } catch (_) {}
      if (!enabled) return;

      final canExact = await _android?.canScheduleExactNotifications() ?? false;
      final mode = canExact ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.inexactAllowWhileIdle;
      final city = selectedCity;
      final cityTz = city.gps ? null : city.tz;
      final now = DateTime.now().add(const Duration(seconds: 5));
      final prayerDetails = _prayerDetails();
      final pre = preMinutes;

      for (var d = 0; d < _daysAhead; d++) {
        final day = DateTime.now().add(Duration(days: d));
        final sch = calculatePrayerTimes(day, city);
        final times = [sch.fajr, sch.dhuhr, sch.asr, sch.maghrib, sch.isha];
        final base = d * 100;

        for (var i = 0; i < 5; i++) {
          if (!prayerOn(i)) continue;
          final t = times[i];
          if (t.isAfter(now)) {
            await _at(
              base + i,
              t,
              'حان الآن موعد صلاة ${_prayerNames[i]}',
              'الله أكبر • حسب توقيت ${city.name}',
              prayerDetails,
              mode,
              cityTzHours: cityTz,
            );
          }
          if (pre > 0) {
            final p = t.subtract(Duration(minutes: pre));
            if (p.isAfter(now)) {
              await _at(
                base + 10 + i,
                p,
                'بقي ${arabicNumber(pre)} دقيقة على صلاة ${_prayerNames[i]}',
                'استعدّ للصلاة وتوضأ',
                _softDetails,
                mode,
                cityTzHours: cityTz,
              );
            }
          }
        }

        if (morningOn) {
          final t = sch.fajr.add(const Duration(minutes: 20));
          if (t.isAfter(now)) {
            await _at(base + 20, t, 'أذكار الصباح', 'ابدأ يومك بذكر الله', _softDetails, mode, cityTzHours: cityTz);
          }
        }
        if (eveningOn) {
          final t = sch.asr.add(const Duration(minutes: 15));
          if (t.isAfter(now)) {
            await _at(base + 21, t, 'أذكار المساء', 'حصّن نفسك بأذكار المساء', _softDetails, mode, cityTzHours: cityTz);
          }
        }
        if (wirdOn) {
          final t = DateTime(day.year, day.month, day.day).add(Duration(minutes: wirdMinute));
          if (t.isAfter(now)) {
            await _at(base + 22, t, 'وردك اليومي من القرآن', 'لا تقطع وردك، ولو صفحة', _softDetails, mode);
          }
        }
        if (kahfOn && day.weekday == DateTime.friday) {
          final t = DateTime(day.year, day.month, day.day, 9);
          if (t.isAfter(now)) {
            await _at(
              base + 23,
              t,
              'يوم الجمعة',
              'لا تنسَ قراءة سورة الكهف والإكثار من الصلاة على النبي ﷺ',
              _softDetails,
              mode,
            );
          }
        }
      }
    } catch (_) {}
  }

  /// تجربة فورية لصوت الأذان والإشعار
  static Future<void> showTest() async {
    await init();
    try {
      await _plugin.show(
        999999,
        'تجربة الأذان — نور القرآن',
        customAdhan ? 'الله أكبر • يتم تشغيل صوت الأذان الآن' : 'هكذا ستظهر تنبيهات الصلاة',
        _prayerDetails(),
      );
    } catch (_) {}
  }

  /// تجربة منبّه مجدول بعد ٥ ثوانٍ للتحقق من عمل الجدولة الفعلية
  static Future<void> scheduleTestIn5Sec() async {
    await init();
    try {
      final canExact = await _android?.canScheduleExactNotifications() ?? false;
      final mode = canExact ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.inexactAllowWhileIdle;
      await _at(
        999998,
        DateTime.now().add(const Duration(seconds: 5)),
        'اختبار منبّه الأذان المجدول',
        'عملت الجدولة بنجاح بحمد الله!',
        _prayerDetails(),
        mode,
      );
    } catch (_) {}
  }
}

class NotifySettingsPage extends StatefulWidget {
  const NotifySettingsPage({super.key});

  @override
  State<NotifySettingsPage> createState() => _NotifySettingsPageState();
}

class _NotifySettingsPageState extends State<NotifySettingsPage> {
  bool _exactOk = false;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final exact = await Notify.canExactAlarms();
    final cnt = await Notify.pendingCount();
    if (mounted) {
      setState(() {
        _exactOk = exact;
        _pending = cnt;
      });
    }
  }

  Future<void> _apply() async {
    await Notify.reschedule();
    await _refreshStatus();
  }

  Future<void> _toggleMaster(bool v) async {
    if (v) {
      final ok = await Notify.requestPermissions();
      if (!ok) {
        if (mounted) toast(context, 'لم يُمنح إذن الإشعارات. فعّله من إعدادات الجهاز.');
        return;
      }
    }
    await prefs.setBool('n_on', v);
    await _apply();
  }

  Future<void> _pickExternal() async {
    final err = await Notify.pickExternalAdhan();
    if (!mounted) return;
    if (err == null) {
      toast(context, 'تمت إضافة صوت الأذان. اضغط «تجربة صوت الأذان» للاستماع إليه');
    } else if (err != 'cancel') {
      toast(context, err);
    }
    await _refreshStatus();
  }

  Future<void> _removeExternal() async {
    await Notify.removeExternalAdhan();
    if (mounted) toast(context, 'تم حذف صوت الأذان الخارجي');
    await _refreshStatus();
  }

  Widget _soundTile(String mode, IconData icon, String title, String subtitle, {Widget? trailing}) {
    final selected = Notify.soundMode == mode;
    return ListTile(
      leading: Icon(icon, color: selected ? kGold : null),
      title: Text(title, style: TextStyle(fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing ?? (selected ? Icon(Icons.check_circle, color: kGreen) : null),
      onTap: () async {
        await Notify.setSoundMode(mode);
        await _refreshStatus();
      },
    );
  }

  Future<void> _toggleSalawat(bool v) async {
    if (v) {
      final ok = await Notify.requestPermissions();
      if (!ok) {
        if (mounted) toast(context, 'لم يُمنح إذن الإشعارات. فعّله من إعدادات الجهاز.');
        return;
      }
    }
    await prefs.setBool('n_sal', v);
    await _apply();
  }

  String _salLabel(int m) => formatTimeAr(DateTime(2024, 1, 1, m ~/ 60, m % 60));

  Future<void> _addSalawatTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'وقت التذكير بالصلاة على النبي ﷺ',
    );
    if (t == null) return;
    await Notify.setSalawatTimes([...Notify.salawatTimes, t.hour * 60 + t.minute]);
    await _apply();
  }

  Future<void> _editSalawatTime(int old) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60));
    if (t == null) return;
    await Notify.setSalawatTimes([...Notify.salawatTimes.where((e) => e != old), t.hour * 60 + t.minute]);
    await _apply();
  }

  Future<void> _removeSalawatTime(int m) async {
    await Notify.setSalawatTimes(Notify.salawatTimes.where((e) => e != m).toList());
    await _apply();
  }

  Future<void> _pickWird() async {
    final m = Notify.wirdMinute;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
    if (t == null) return;
    await prefs.setInt('n_wird_min', t.hour * 60 + t.minute);
    await _apply();
  }

  @override
  Widget build(BuildContext context) {
    final on = Notify.enabled;
    final wm = Notify.wirdMinute;
    final wirdTime = formatTimeAr(DateTime(2024, 1, 1, wm ~/ 60, wm % 60));

    Widget sw(String title, String key, bool def, {String? subtitle}) => SwitchListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          value: prefs.getBool(key) ?? def,
          onChanged: (v) async {
            await prefs.setBool(key, v);
            await _apply();
          },
        );

    return Scaffold(
      appBar: AppBar(title: const Text('تنبيهات الصلاة والأذان')),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: SwitchListTile(
                title: const Text('تفعيل التنبيهات والأذان', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('حسب موقعك: ${selectedCity.name}'),
                value: on,
                onChanged: _toggleMaster,
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
              child: Text('الصلاة على النبي ﷺ', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('تذكير صوتي بالصلاة على النبي ﷺ'),
                    subtitle: const Text('في الأوقات التي تحددها أنت فقط، كل يوم'),
                    value: Notify.salawatOn,
                    onChanged: _toggleSalawat,
                  ),
                  if (Notify.salawatOn) ...[
                    for (final m in Notify.salawatTimes)
                      ListTile(
                        leading: const Icon(Icons.access_time),
                        title: Text(_salLabel(m), style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: const Text('كل يوم'),
                        trailing: IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _removeSalawatTime(m),
                        ),
                        onTap: () => _editSalawatTime(m),
                      ),
                    ListTile(
                      leading: Icon(Icons.add_alarm, color: kGreen),
                      title: const Text('إضافة وقت'),
                      onTap: _addSalawatTime,
                    ),
                    ListTile(
                      leading: Icon(Icons.volume_up, color: kGreen),
                      title: const Text('تجربة التذكير الآن'),
                      onTap: Notify.showSalawatTest,
                    ),
                  ],
                ],
              ),
            ),
            if (on) ...[
              // بطاقة التشخيص والحالة المباشرة
              Card(
                color: (_exactOk && Notify.customAdhan)
                    ? kGreen.withValues(alpha: .16)
                    : Colors.orange.withValues(alpha: .14),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _exactOk ? Icons.verified_user : Icons.warning_amber_rounded,
                            color: _exactOk ? kGreen : Colors.orange,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'حالة المنبّه: ${_exactOk ? 'دقيق ومفعّل' : 'يحتاج إذن المنبّه الدقيق'} • ${arabicNumber(_pending)} تنبيه مجدول',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        switch (Notify.soundMode) {
                          'external' => 'يعمل الأذان بالملف الذي اخترته: ${Notify.externalName ?? ''}',
                          'builtin' => 'صوت الأذان مدمج وجاهز للعمل بدون إنترنت.',
                          _ => 'سيتم استخدام نغمة النظام. يمكنك اختيار ملف أذان من جهازك أدناه.',
                        },
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (!_exactOk) ...[
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            await Notify.requestPermissions();
                            await _apply();
                          },
                          icon: const Icon(Icons.alarm_on, size: 18),
                          label: const Text('منح إذن المنبّهات الدقيقة الآن'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('الصلوات', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < 5; i++) sw(_prayerNames[i], 'n_p$i', true),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 6),
                child: Text('التنبيه قبل الصلاة', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              // استبدال SegmentedButton بـ Wrap من ChoiceChips لإصلاح تكسّر كلمة "بدون"
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [0, 5, 10, 15, 30])
                    ChoiceChip(
                      label: Text(m == 0 ? 'بدون' : '${arabicNumber(m)} دقيقة'),
                      selected: Notify.preMinutes == m,
                      onSelected: (_) async {
                        await prefs.setInt('n_pre', m);
                        await _apply();
                      },
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('صوت الأذان', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Card(
                child: Column(
                  children: [
                    if (Notify.externalUri != null)
                      _soundTile(
                        'external',
                        Icons.library_music,
                        'ملفي الخاص',
                        Notify.externalName ?? 'ملف صوتي',
                        trailing: IconButton(
                          tooltip: 'حذف الصوت الخارجي',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _removeExternal,
                        ),
                      ),
                    if (kHasAdhanSound) _soundTile('builtin', Icons.mosque, 'الأذان المدمج', 'يعمل بدون إنترنت'),
                    _soundTile('system', Icons.notifications, 'نغمة الإشعار الافتراضية', 'نغمة النظام'),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.upload_file, color: kGreen),
                      title: Text(Notify.externalUri == null ? 'إضافة صوت أذان من جهازك' : 'تغيير ملف الأذان الخارجي'),
                      subtitle: const Text('mp3 أو m4a أو ogg أو wav • أندرويد ١٠ فأحدث'),
                      onTap: _pickExternal,
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('الأذكار والورد', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Card(
                child: Column(
                  children: [
                    sw('أذكار الصباح', 'n_morning', true, subtitle: 'بعد الفجر بعشرين دقيقة'),
                    sw('أذكار المساء', 'n_evening', true, subtitle: 'بعد العصر بربع ساعة'),
                    sw('سورة الكهف يوم الجمعة', 'n_kahf', true, subtitle: 'الساعة ٩ صباحًا'),
                    sw('تذكير الورد اليومي', 'n_wird', false),
                    if (Notify.wirdOn)
                      ListTile(
                        leading: const Icon(Icons.schedule),
                        title: const Text('وقت تذكير الورد'),
                        trailing: Text(wirdTime, style: const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: _pickWird,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.volume_up, color: kGreen),
                      title: const Text('تجربة صوت الأذان فورًا'),
                      subtitle: const Text('تأكد من رفع صوت المنبّه/الإشعارات في الهاتف'),
                      onTap: Notify.showTest,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.timer_outlined, color: kGold),
                      title: const Text('اختبار الجدولة (يؤذّن بعد ٥ ثوانٍ)'),
                      subtitle: const Text('أغلق الشاشة بعد الضغط للتحقق من عمل المنبّه بالخلفية'),
                      onTap: () async {
                        await Notify.scheduleTestIn5Sec();
                        if (context.mounted) toast(context, 'سيعمل اختبار الأذان بعد ٥ ثوانٍ...');
                      },
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'ملاحظة مهمة لأجهزة سامسونج وشاومي: استثنِ التطبيق من «توفير البطارية» في إعدادات الجهاز، وتأكد من عدم وضع الهاتف على الصامت أو «عدم الإزعاج» ليظهر صوت الأذان بوضوح.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
