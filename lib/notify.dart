import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'main.dart';
import 'prayer_times.dart';
import 'quran_page.dart';

/// يُفعَّل تلقائيًا من خطوة البناء إذا وُجد الملف native/res/raw/adhan.mp3
const kHasAdhanSound = bool.fromEnvironment('ADHAN');

const _prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const _daysAhead = 14;

/// معرّفات قنوات جديدة (v4) لإعادة تسجيل صوت الأذان وخصائص المنبّه وحذف القنوات القديمة المخزّنة في أندرويد
const _kAdhanChannelId = 'prayer_adhan_v4';
const _kDefaultPrayerChannelId = 'prayer_default_v4';
const _kReminderChannelId = 'reminders_v4';
const _kSalawatChannelId = 'salawat_voice_v1';

const _kLegacyChannelIds = [
  'prayer_adhan_v3',
  'prayer_adhan_v2',
  'prayer_adhan_v1',
  'prayer_default_v3',
  'prayer_default_v2',
  'prayer_default_v1',
  'reminders_v3',
  'prayer_adhan',
  'prayer_channel',
];

class Notify {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static AudioPlayer? _previewPlayer;
  static bool _ready = false;
  static String? lastError;

  static const _kAuthority = 'com.noor.noor_quran.fileprovider';

  static String? get customAdhanPath => prefs.getString('n_ext_adhan_path');
  static String? get customAdhanName => prefs.getString('n_ext_adhan_name');
  static bool get hasExternalAdhan {
    final p = customAdhanPath;
    return p != null && p.isNotEmpty && File(p).existsSync();
  }

  static String? get customSalawatPath => prefs.getString('n_ext_salawat_path');
  static String? get customSalawatName => prefs.getString('n_ext_salawat_name');
  static bool get hasExternalSalawat {
    final p = customSalawatPath;
    return p != null && p.isNotEmpty && File(p).existsSync();
  }

  static String get _activeAdhanChannelId =>
      hasExternalAdhan ? (prefs.getString('n_ext_adhan_ch') ?? _kAdhanChannelId) : _kAdhanChannelId;
  static String get _activeSalawatChannelId =>
      hasExternalSalawat ? (prefs.getString('n_ext_salawat_ch') ?? _kSalawatChannelId) : _kSalawatChannelId;

  static UriAndroidNotificationSound? _extSoundUri(String? path) {
    if (path == null || path.isEmpty || !File(path).existsSync()) return null;
    final name = path.split(Platform.pathSeparator).last;
    return UriAndroidNotificationSound('content://$_kAuthority/custom_sounds/$name');
  }

  static Future<String?> _pickAndCopyAudio(String slot) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
        withData: false,
      );
      if (res == null || res.files.isEmpty) return null;
      final f = res.files.single;
      final srcPath = f.path;
      if (srcPath == null || srcPath.isEmpty) {
        lastError = 'تعذّر قراءة مسار الملف المختار';
        return null;
      }
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/custom_sounds');
      if (!dir.existsSync()) dir.createSync(recursive: true);

      final dot = f.name.lastIndexOf('.');
      final rawExt = dot != -1 ? f.name.substring(dot + 1).toLowerCase() : 'mp3';
      final ext = rawExt.replaceAll(RegExp(r'[^a-z0-9]'), '').isEmpty ? 'mp3' : rawExt.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final dest = File('${dir.path}/$slot.$ext');
      await File(srcPath).copy(dest.path);

      final ts = DateTime.now().millisecondsSinceEpoch;
      await prefs.setString('n_ext_${slot}_path', dest.path);
      await prefs.setString('n_ext_${slot}_name', f.name);
      await prefs.setString('n_ext_${slot}_ch', '${slot}_ext_$ts');
      if (slot == 'adhan') await prefs.setBool('n_adhan', true);
      if (slot == 'salawat') await prefs.setBool('n_salawat', true);
      await _createChannels();
      await reschedule();
      lastError = null;
      return f.name;
    } catch (e) {
      lastError = '$e';
      return null;
    }
  }

  static Future<String?> pickCustomAdhan() => _pickAndCopyAudio('adhan');
  static Future<String?> pickCustomSalawat() => _pickAndCopyAudio('salawat');

  static Future<void> clearCustomAdhan() async {
    final p = customAdhanPath;
    if (p != null) {
      try {
        final f = File(p);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    await prefs.remove('n_ext_adhan_path');
    await prefs.remove('n_ext_adhan_name');
    await prefs.remove('n_ext_adhan_ch');
    await _createChannels();
    await reschedule();
  }

  static Future<void> clearCustomSalawat() async {
    final p = customSalawatPath;
    if (p != null) {
      try {
        final f = File(p);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    await prefs.remove('n_ext_salawat_path');
    await prefs.remove('n_ext_salawat_name');
    await prefs.remove('n_ext_salawat_ch');
    await _createChannels();
    await reschedule();
  }

  static Future<bool> previewFile(String path) async {
    try {
      _previewPlayer ??= AudioPlayer();
      await _previewPlayer!.stop();
      await _previewPlayer!.setFilePath(path);
      await _previewPlayer!.play();
      return true;
    } catch (e) {
      lastError = '$e';
      return false;
    }
  }

  static Future<void> stopPreview() async {
    try {
      await _previewPlayer?.stop();
    } catch (_) {}
  }

  static bool get enabled => prefs.getBool('n_on') ?? false;
  static bool prayerOn(int i) => prefs.getBool('n_p$i') ?? true;
  static int get preMinutes => prefs.getInt('n_pre') ?? 0;
  static bool get morningOn => prefs.getBool('n_morning') ?? true;
  static bool get eveningOn => prefs.getBool('n_evening') ?? true;
  static bool get wirdOn => prefs.getBool('n_wird') ?? false;
  static int get wirdMinute => prefs.getInt('n_wird_min') ?? 21 * 60;
  static bool get kahfOn => prefs.getBool('n_kahf') ?? true;
  static bool get salawatOn => prefs.getBool('n_salawat') ?? false;
  static int get salawatHours => (prefs.getInt('n_salawat_h') ?? 3).clamp(1, 6);
  static bool get customAdhan => (kHasAdhanSound || hasExternalAdhan) && (prefs.getBool('n_adhan') ?? true);

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('ic_stat_noor')),
      );
      await _createChannels();
      lastError = null;
      _ready = true;
    } catch (e) {
      lastError = '$e';
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// تسجيل قنوات الإشعارات صراحةً بصوت الأذان وخصائص المنبّه (Alarm)
  static Future<void> _createChannels() async {
    final android = _android;
    if (android == null) return;
    try {
      // حذف القنوات القديمة حتى لا يعيد أندرويد استخدام قناة صامتة أو قديمة
      for (final oldId in _kLegacyChannelIds) {
        try {
          await android.deleteNotificationChannel(oldId);
        } catch (_) {}
      }
      if (hasExternalAdhan) {
        final extSound = _extSoundUri(customAdhanPath);
        if (extSound != null) {
          try {
            await android.createNotificationChannel(
              AndroidNotificationChannel(
                _activeAdhanChannelId,
                'أذان ومواقيت الصلاة (صوت مخصص)',
                description: 'تشغيل صوت الأذان الخارجي المختار',
                importance: Importance.max,
                playSound: true,
                enableVibration: true,
                sound: extSound,
                audioAttributesUsage: AudioAttributesUsage.alarm,
              ),
            );
          } catch (_) {
            try {
              await android.createNotificationChannel(
                AndroidNotificationChannel(
                  _activeAdhanChannelId,
                  'أذان ومواقيت الصلاة (صوت مخصص)',
                  description: 'تشغيل صوت الأذان الخارجي المختار',
                  importance: Importance.max,
                  playSound: true,
                  enableVibration: true,
                  sound: extSound,
                ),
              );
            } catch (_) {}
          }
        }
      }
      if (hasExternalSalawat) {
        final extSal = _extSoundUri(customSalawatPath);
        if (extSal != null) {
          try {
            await android.createNotificationChannel(
              AndroidNotificationChannel(
                _activeSalawatChannelId,
                'الصلاة على النبي ﷺ (صوت مخصص)',
                description: 'تشغيل صوت التذكير الخارجي المختار',
                importance: Importance.high,
                playSound: true,
                enableVibration: true,
                sound: extSal,
              ),
            );
          } catch (_) {}
        }
      }
      if (kHasAdhanSound) {
        try {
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
        } catch (_) {
          // بديل آمن لبعض إصدارات أندرويد 10 التي ترفض سمات المنبّه المخصصة للقناة
          await android.createNotificationChannel(
            const AndroidNotificationChannel(
              _kAdhanChannelId,
              'أذان ومواقيت الصلاة',
              description: 'تشغيل صوت الأذان عند دخول وقت الصلاة',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
              sound: RawResourceAndroidNotificationSound('adhan'),
            ),
          );
        }
      }
      try {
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
      } catch (_) {}
      try {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            _kSalawatChannelId,
            'الصلاة على النبي ﷺ',
            description: 'تذكير صوتي ناطق: صلِّ على محمد',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
            sound: RawResourceAndroidNotificationSound('salawat'),
          ),
        );
      } catch (_) {}
      try {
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
    } catch (_) {}
  }

  /// يطلب إذن الإشعارات (أندرويد ١٣+) وإذن المنبّهات الدقيقة.
  static Future<bool> requestPermissions() async {
    await init();
    var ok = true;
    // على أندرويد 10 و11 لا يُطلب إذن الإشعارات أو المنبّه الدقيق برمجيًا
    try {
      ok = await _android?.requestNotificationsPermission() ?? true;
    } catch (_) {
      ok = true;
    }
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
    return ok;
  }

  static Future<bool> canExactAlarms() async {
    await init();
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      // في أندرويد 10 و11 المنبّه الدقيق متاح افتراضيًا
      return true;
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
    final ext = hasExternalAdhan && (prefs.getBool('n_adhan') ?? true);
    final bundled = kHasAdhanSound && (prefs.getBool('n_adhan') ?? true);
    final chId = ext ? _activeAdhanChannelId : (bundled ? _kAdhanChannelId : _kDefaultPrayerChannelId);
    final AndroidNotificationSound? snd = ext
        ? _extSoundUri(customAdhanPath)
        : (bundled ? const RawResourceAndroidNotificationSound('adhan') : null);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        chId,
        (ext || bundled) ? 'أذان ومواقيت الصلاة' : 'تنبيه مواقيت الصلاة',
        channelDescription: 'تنبيه عند دخول وقت الصلاة',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        sound: snd,
      ),
    );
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

  static NotificationDetails get _salawatDetails {
    final ext = hasExternalSalawat;
    final AndroidNotificationSound snd = ext
        ? (_extSoundUri(customSalawatPath) ?? const RawResourceAndroidNotificationSound('salawat'))
        : const RawResourceAndroidNotificationSound('salawat');
    return NotificationDetails(
      android: AndroidNotificationDetails(
        ext ? _activeSalawatChannelId : _kSalawatChannelId,
        'الصلاة على النبي ﷺ',
        channelDescription: 'تذكير صوتي ناطق: صلِّ على محمد',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        sound: snd,
      ),
    );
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
              _salawatDetails,
              mode,
            );
          }
        }
        // تذكير الصلاة على النبي ﷺ بصوت ناطق خلال ساعات النهار (٨ ص - ١٠ م) لأول ٣ أيام
        if (salawatOn && d < 3) {
          final step = salawatHours;
          var slot = 0;
          for (var hour = 8; hour <= 22; hour += step) {
            final t = DateTime(day.year, day.month, day.day, hour);
            if (t.isAfter(now)) {
              await _at(
                base + 30 + slot,
                t,
                'صلِّ على محمد ﷺ',
                'اللهم صلِّ وسلِّم على نبينا محمد',
                _salawatDetails,
                mode,
              );
            }
            slot++;
          }
        }
      }
    } catch (_) {}
  }

  /// تجربة فورية لصوت التذكير بالصلاة على النبي ﷺ
  static Future<bool> showSalawatTest() async {
    await init();
    try {
      await _plugin.cancel(999997);
      await _plugin.show(
        999997,
        'صلِّ على محمد ﷺ',
        'اللهم صلِّ وسلِّم على نبينا محمد',
        _salawatDetails,
      );
      lastError = null;
      return true;
    } catch (e) {
      lastError = '$e';
      return false;
    }
  }

  /// تجربة فورية لصوت الأذان والإشعار
  static Future<bool> showTest() async {
    await init();
    try {
      // إلغاء الإشعار التجريبي السابق لضمان إعادة تشغيل الصوت من البداية
      await _plugin.cancel(999999);
      await _plugin.show(
        999999,
        'تجربة الأذان — نور القرآن',
        customAdhan ? 'الله أكبر • يتم تشغيل صوت الأذان الآن' : 'هكذا ستظهر تنبيهات الصلاة',
        _prayerDetails(),
      );
      lastError = null;
      return true;
    } catch (e) {
      lastError = '$e';
      return false;
    }
  }

  /// تجربة منبّه مجدول بعد ٥ ثوانٍ للتحقق من عمل الجدولة الفعلية
  static Future<void> scheduleTestIn5Sec() async {
    await init();
    try {
      final canExact = await _android?.canScheduleExactNotifications() ?? false;
      final mode = canExact ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.inexactAllowWhileIdle;
      await _plugin.cancel(999998);
      await _at(
        999998,
        DateTime.now().add(const Duration(seconds: 5)),
        'اختبار منبّه الأذان المجدول',
        'عملت الجدولة بنجاح بحمد الله!',
        _prayerDetails(),
        mode,
      );
      lastError = null;
    } catch (e) {
      lastError = '$e';
    }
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
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
          children: [
            Card(
              child: SwitchListTile(
                title: const Text('تفعيل التنبيهات والأذان', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('حسب موقعك: ${selectedCity.name}'),
                value: on,
                onChanged: _toggleMaster,
              ),
            ),
            if (on) ...[
              // بطاقة التشخيص والحالة المباشرة
              Card(
                color: (_exactOk && kHasAdhanSound)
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
                        kHasAdhanSound
                            ? 'صوت الأذان مدمج وجاهز للعمل بدون إنترنت.'
                            : 'صوت الأذان المخصص غير مدمج في هذه النسخة، سيتم استخدام نغمة النظام.',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (Notify.lastError != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'ملاحظة تقنية: ${Notify.lastError}',
                          style: const TextStyle(fontSize: 11, color: Colors.redAccent),
                        ),
                      ],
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
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    if (kHasAdhanSound || Notify.hasExternalAdhan)
                      sw(
                        'تشغيل صوت الأذان الكامل',
                        'n_adhan',
                        true,
                        subtitle: Notify.hasExternalAdhan
                            ? 'صوت خارجي: ${Notify.customAdhanName ?? 'ملف مخصص'}'
                            : 'صوت الأذان المدمج (يعمل بدون إنترنت)',
                      ),
                    ListTile(
                      leading: const Icon(Icons.audio_file_outlined, color: kGreen),
                      title: const Text('اختيار صوت أذان خارجي من الهاتف'),
                      subtitle: const Text('يعمل على جميع إصدارات أندرويد (MP3 / WAV / OGG / M4A)'),
                      trailing: Notify.hasExternalAdhan
                          ? IconButton(
                              tooltip: 'العودة للصوت الافتراضي',
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () async {
                                await Notify.clearCustomAdhan();
                                if (mounted) {
                                  setState(() {});
                                  toast(context, 'تمت العودة لصوت الأذان الافتراضي');
                                }
                              },
                            )
                          : const Icon(Icons.chevron_left),
                      onTap: () async {
                        final name = await Notify.pickCustomAdhan();
                        if (mounted) {
                          setState(() {});
                          if (name != null) {
                            toast(context, 'تم اعتماد صوت الأذان: $name');
                          } else if (Notify.lastError != null) {
                            toast(context, 'تعذّر إضافة الملف: ${Notify.lastError}');
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('التذكير بالصلاة على النبي ﷺ (صوت ناطق)', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Card(
                child: Column(
                  children: [
                    sw(
                      'تفعيل صوت «صلِّ على محمد»',
                      'n_salawat',
                      false,
                      subtitle: 'يعمل بدون إنترنت من الساعة ٨ صباحًا حتى ١٠ مساءً',
                    ),
                    if (Notify.salawatOn) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('التكرار كل:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final h in const [1, 2, 3, 6])
                                  ChoiceChip(
                                    label: Text(
                                      h == 1
                                          ? 'كل ساعة'
                                          : (h == 2 ? 'كل ساعتين' : 'كل ${arabicNumber(h)} ساعات'),
                                    ),
                                    selected: Notify.salawatHours == h,
                                    onSelected: (_) async {
                                      await prefs.setInt('n_salawat_h', h);
                                      await _apply();
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.audio_file_outlined, color: kGreen),
                      title: const Text('اختيار صوت خارجي للصلاة على النبي ﷺ'),
                      subtitle: Text(
                        Notify.hasExternalSalawat
                            ? 'صوت خارجي: ${Notify.customSalawatName ?? 'ملف مخصص'}'
                            : 'الافتراضي: الصوت الناطق المدمج «صلِّ على محمد»',
                      ),
                      trailing: Notify.hasExternalSalawat
                          ? IconButton(
                              tooltip: 'العودة للصوت الناطق المدمج',
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () async {
                                await Notify.clearCustomSalawat();
                                if (mounted) {
                                  setState(() {});
                                  toast(context, 'تمت العودة للصوت الناطق المدمج');
                                }
                              },
                            )
                          : const Icon(Icons.chevron_left),
                      onTap: () async {
                        final name = await Notify.pickCustomSalawat();
                        if (mounted) {
                          setState(() {});
                          if (name != null) {
                            toast(context, 'تم اعتماد صوت التذكير: $name');
                          } else if (Notify.lastError != null) {
                            toast(context, 'تعذّر إضافة الملف: ${Notify.lastError}');
                          }
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.record_voice_over, color: kGreen),
                      title: const Text('تجربة صوت «صلِّ على محمد» فورًا'),
                      onTap: () async {
                        final p = Notify.customSalawatPath;
                        final ok = Notify.hasExternalSalawat && p != null
                            ? await Notify.previewFile(p)
                            : await Notify.showSalawatTest();
                        if (context.mounted) {
                          toast(
                            context,
                            ok
                                ? 'تم تشغيل التذكير الصوتي: صلِّ على محمد ﷺ'
                                : 'تعذّر التشغيل: ${Notify.lastError ?? 'تحقق من الأذونات'}',
                          );
                        }
                      },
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
                      leading: const Icon(Icons.volume_up, color: kGreen),
                      title: const Text('تجربة صوت الأذان فورًا'),
                      subtitle: const Text('تأكد من رفع صوت المنبّه/الإشعارات في الهاتف'),
                      onTap: () async {
                        final p = Notify.customAdhanPath;
                        final ok = Notify.hasExternalAdhan && p != null
                            ? await Notify.previewFile(p)
                            : await Notify.showTest();
                        if (context.mounted) {
                          toast(
                            context,
                            ok
                                ? (Notify.customAdhan
                                    ? 'تم إرسال إشعار الأذان الصوتي الآن'
                                    : 'تم إرسال تنبيه بنغمة النظام')
                                : 'تعذّر تشغيل الإشعار: ${Notify.lastError ?? 'تحقق من الأذونات'}',
                          );
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.timer_outlined, color: kGold),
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
                  'ملاحظة مهمة (أندرويد ١٠ وأحدث): لا يحتاج صوت الأذان إلى إصدار أندرويد أحدث؛ فهو مدمج ويعمل مباشرةً من داخل التطبيق. على أجهزة سامسونج وشاومي استثنِ التطبيق من «توفير البطارية» وتأكد من عدم وضع الهاتف على الصامت.',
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
