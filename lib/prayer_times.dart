import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';

import 'main.dart';
import 'notify.dart';
import 'quran_page.dart';

class CityLocation {
  const CityLocation(this.name, this.country, this.lat, this.lng, this.tz,
      {this.defaultMethod = 0, this.gps = false});
  final String name;
  final String country;
  final double lat;
  final double lng;
  final double tz;
  final int defaultMethod;

  /// موقع محدَّد بالـGPS: فرق التوقيت يُؤخذ من الجهاز لكل تاريخ (يراعي التوقيت الصيفي).
  final bool gps;
}

const kCities = <CityLocation>[
  CityLocation('صنعاء', 'اليمن', 15.3694, 44.1910, 3.0),
  CityLocation('عدن', 'اليمن', 12.7855, 45.0187, 3.0),
  CityLocation('تعز', 'اليمن', 13.5779, 44.0170, 3.0),
  CityLocation('المكلا', 'اليمن', 14.5425, 49.1242, 3.0),
  CityLocation('مكة المكرمة', 'السعودية', 21.4225, 39.8262, 3.0),
  CityLocation('المدينة المنورة', 'السعودية', 24.4672, 39.6111, 3.0),
  CityLocation('الرياض', 'السعودية', 24.7136, 46.6753, 3.0),
  CityLocation('جدة', 'السعودية', 21.4858, 39.1925, 3.0),
  CityLocation('الدمام', 'السعودية', 26.4207, 50.0888, 3.0),
  CityLocation('القاهرة', 'مصر', 30.0444, 31.2357, 2.0, defaultMethod: 2),
  CityLocation('الإسكندرية', 'مصر', 31.2001, 29.9187, 2.0, defaultMethod: 2),
  CityLocation('دبي', 'الإمارات', 25.2048, 55.2708, 4.0),
  CityLocation('أبوظبي', 'الإمارات', 24.4539, 54.3773, 4.0),
  CityLocation('الدوحة', 'قطر', 25.2854, 51.5310, 3.0),
  CityLocation('الكويت', 'الكويت', 29.3759, 47.9774, 3.0),
  CityLocation('المنامة', 'البحرين', 26.2285, 50.5860, 3.0),
  CityLocation('مسقط', 'عُمان', 23.5880, 58.3829, 4.0),
  CityLocation('عمّان', 'الأردن', 31.9454, 35.9284, 3.0, defaultMethod: 1),
  CityLocation('القدس', 'فلسطين', 31.7683, 35.2137, 2.0, defaultMethod: 1),
  CityLocation('غزة', 'فلسطين', 31.5017, 34.4668, 2.0, defaultMethod: 2),
  CityLocation('بغداد', 'العراق', 33.3152, 44.3661, 3.0, defaultMethod: 1),
  CityLocation('دمشق', 'سوريا', 33.5138, 36.2765, 3.0, defaultMethod: 1),
  CityLocation('بيروت', 'لبنان', 33.8938, 35.5018, 2.0, defaultMethod: 1),
  CityLocation('الخرطوم', 'السودان', 15.5007, 32.5599, 2.0, defaultMethod: 2),
  CityLocation('طرابلس', 'ليبيا', 32.8872, 13.1913, 2.0, defaultMethod: 2),
  CityLocation('تونس', 'تونس', 36.8065, 10.1815, 1.0, defaultMethod: 1),
  CityLocation('الجزائر', 'الجزائر', 36.7538, 3.0588, 1.0, defaultMethod: 1),
  CityLocation('الرباط', 'المغرب', 34.0209, -6.8416, 1.0, defaultMethod: 1),
  CityLocation('نواكشوط', 'موريتانيا', 18.0735, -15.9582, 0.0, defaultMethod: 1),
  CityLocation('إسطنبول', 'تركيا', 41.0082, 28.9784, 3.0, defaultMethod: 1),
  CityLocation('كوالالمبور', 'ماليزيا', 3.1390, 101.6869, 8.0, defaultMethod: 1),
  CityLocation('جاكرتا', 'إندونيسيا', -6.2088, 106.8456, 7.0, defaultMethod: 1),
  CityLocation('إسلام آباد', 'باكستان', 33.6844, 73.0479, 5.0, defaultMethod: 3),
  CityLocation('لندن', 'بريطانيا', 51.5072, -0.1276, 0.0, defaultMethod: 1),
  CityLocation('باريس', 'فرنسا', 48.8566, 2.3522, 1.0, defaultMethod: 1),
  CityLocation('برلين', 'ألمانيا', 52.5200, 13.4050, 1.0, defaultMethod: 1),
  CityLocation('نيويورك', 'أمريكا', 40.7128, -74.0060, -5.0, defaultMethod: 4),
  CityLocation('تورونتو', 'كندا', 43.6532, -79.3832, -5.0, defaultMethod: 4),
];

class CalcMethod {
  const CalcMethod(this.name, this.fajrAngle, {this.ishaAngle, this.ishaMinutes});
  final String name;
  final double fajrAngle;
  final double? ishaAngle;
  final int? ishaMinutes;
}

const kCalcMethods = <CalcMethod>[
  CalcMethod('أم القرى (مكة المكرمة)', 18.5, ishaMinutes: 90),
  CalcMethod('رابطة العالم الإسلامي', 18.0, ishaAngle: 17.0),
  CalcMethod('الهيئة المصرية العامة للمساحة', 19.5, ishaAngle: 17.5),
  CalcMethod('جامعة العلوم الإسلامية بكراتشي', 18.0, ishaAngle: 18.0),
  CalcMethod('الجمعية الإسلامية لأمريكا الشمالية (ISNA)', 15.0, ishaAngle: 15.0),
];

bool get useGps => prefs.getBool('useGps') ?? false;

CityLocation get selectedCity {
  if (useGps && prefs.containsKey('gpsLat') && prefs.containsKey('gpsLng')) {
    final lat = prefs.getDouble('gpsLat') ?? 0;
    final lng = prefs.getDouble('gpsLng') ?? 0;
    final arabia = lat > 12 && lat < 32 && lng > 34 && lng < 60;
    return CityLocation(
      'موقعي الحالي',
      'تحديد تلقائي',
      lat,
      lng,
      DateTime.now().timeZoneOffset.inMinutes / 60.0,
      defaultMethod: arabia ? 0 : 1,
      gps: true,
    );
  }
  final idx = (prefs.getInt('cityIdx') ?? 0).clamp(0, kCities.length - 1);
  return kCities[idx];
}

int get selectedCalcMethod => (prefs.getInt('calcMethod') ?? selectedCity.defaultMethod).clamp(0, kCalcMethods.length - 1);
bool get isHanafiAsr => prefs.getBool('hanafiAsr') ?? false;
// ---------- التعديل اليدوي للمواقيت ----------
// الفهارس: ٠ الفجر، ١ الشروق، ٢ الظهر، ٣ العصر، ٤ المغرب، ٥ العشاء
const kPrayerLabels = ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const kMaxManualOffset = 120;

/// فرق بالدقائق يُضاف (أو يُطرح) من الوقت المحسوب تلقائيًا.
int manualOffset(int i) => (prefs.getInt('adj_off_$i') ?? 0).clamp(-kMaxManualOffset, kMaxManualOffset);

/// هل لهذه الصلاة وقت ثابت يدوي يتجاهل الحساب الفلكي؟
bool manualFixedOn(int i) => prefs.getBool('adj_fix_on_$i') ?? false;

/// الوقت الثابت بالدقائق منذ منتصف الليل.
int manualFixedMinutes(int i) => (prefs.getInt('adj_fix_$i') ?? 12 * 60).clamp(0, 1439);

bool get hasManualAdjustments {
  for (var i = 0; i < 6; i++) {
    if (manualFixedOn(i) || manualOffset(i) != 0) return true;
  }
  return false;
}

Future<void> resetManualAdjustments() async {
  for (var i = 0; i < 6; i++) {
    await prefs.remove('adj_off_$i');
    await prefs.remove('adj_fix_on_$i');
    await prefs.remove('adj_fix_$i');
  }
}

int get hijriOffset => (prefs.getInt('hijriOffset') ?? 1).clamp(-2, 2);

// ---------- التاريخ الهجري (خوارزمية كويتية دقيقة) ----------
const _hijriMonths = <String>[
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

String hijriDateArabic(DateTime d) {
  final adj = d.add(Duration(days: hijriOffset));
  var day = adj.day;
  var month = adj.month;
  var year = adj.year;
  if (month < 3) {
    year -= 1;
    month += 12;
  }
  final a = year ~/ 100;
  final b = 2 - a + (a ~/ 4);
  final jd = (365.25 * (year + 4716)).floor() + (30.6001 * (month + 1)).floor() + day + b - 1524;
  var l = jd - 1948440 + 10632;
  final n = ((l - 1) / 10631).floor();
  l = l - 10631 * n + 354;
  final j = ((10985 - l) / 5316).floor() * ((50 * l) / 17719).floor() +
      (l / 5670).floor() * ((43 * l) / 15238).floor();
  l = l - ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() - (j / 16).floor() * ((15238 * j) / 43).floor() + 29;
  final hMonth = ((24 * l) / 709).floor().clamp(1, 12);
  final hDay = l - ((709 * hMonth) / 24).floor();
  final hYear = 30 * n + j - 30;
  return '${arabicNumber(hDay)} ${_hijriMonths[hMonth - 1]} ${arabicNumber(hYear)} هـ';
}

// ---------- حساب اتجاه القبلة ----------
double qiblaBearing(double lat, double lng) {
  const kaabaLat = 21.422487 * pi / 180.0;
  const kaabaLng = 39.826206 * pi / 180.0;
  final phi = lat * pi / 180.0;
  final dLng = kaabaLng - (lng * pi / 180.0);
  final y = sin(dLng);
  final x = cos(phi) * tan(kaabaLat) - sin(phi) * cos(dLng);
  return (atan2(y, x) * 180.0 / pi + 360.0) % 360.0;
}

String compassDirectionAr(double deg) {
  const dirs = ['الشمال', 'الشمال الشرقي', 'الشرق', 'الجنوب الشرقي', 'الجنوب', 'الجنوب الغربي', 'الغرب', 'الشمال الغربي'];
  return dirs[((deg + 22.5) % 360 ~/ 45)];
}

// ---------- محرك حساب مواقيت الصلاة الفلكي (بدون إنترنت) ----------
class PrayerSchedule {
  const PrayerSchedule(this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha);
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha;

  List<(String, DateTime, IconData)> get all => [
        ('الفجر', fajr, Icons.dark_mode_outlined),
        ('الشروق', sunrise, Icons.wb_twilight),
        ('الظهر', dhuhr, Icons.wb_sunny),
        ('العصر', asr, Icons.sunny_snowing),
        ('المغرب', maghrib, Icons.nights_stay_outlined),
        ('العشاء', isha, Icons.bedtime),
      ];
}

double _d2r(double d) => d * pi / 180.0;
double _r2d(double r) => r * 180.0 / pi;

double _julianDay(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + d + b - 1524.5;
}

/// [manual] = false يعيد الأوقات الفلكية الخام بدون أي تعديل يدوي.
PrayerSchedule calculatePrayerTimes(DateTime date, CityLocation city,
    {int? methodIdx, bool? hanafi, bool manual = true}) {
  final method = kCalcMethods[(methodIdx ?? selectedCalcMethod).clamp(0, kCalcMethods.length - 1)];
  final asrFactor = (hanafi ?? isHanafiAsr) ? 2.0 : 1.0;

  final jd = _julianDay(date.year, date.month, date.day) - city.lng / (15.0 * 24.0);
  final d = jd - 2451545.0;

  final g = (357.529 + 0.98560028 * d) % 360;
  final q = (280.459 + 0.98564736 * d) % 360;
  final l = (q + 1.915 * sin(_d2r(g)) + 0.020 * sin(_d2r(2 * g))) % 360;
  final e = 23.439 - 0.00000036 * d;

  final ra = (_r2d(atan2(cos(_d2r(e)) * sin(_d2r(l)), cos(_d2r(l)))) / 15.0 + 24.0) % 24.0;
  final decl = _r2d(asin(sin(_d2r(e)) * sin(_d2r(l))));
  var eqt = q / 15.0 - ra;
  if (eqt > 12) eqt -= 24;
  if (eqt < -12) eqt += 24;

  final tzOffset =
      city.gps ? DateTime(date.year, date.month, date.day, 12).timeZoneOffset.inMinutes / 60.0 : city.tz;
  final dhuhrH = 12.0 + tzOffset - city.lng / 15.0 - eqt;

  double sunAngleTime(double angle) {
    final num = -sin(_d2r(angle)) - sin(_d2r(city.lat)) * sin(_d2r(decl));
    final den = cos(_d2r(city.lat)) * cos(_d2r(decl));
    final cosVal = (num / den).clamp(-1.0, 1.0);
    return _r2d(acos(cosVal)) / 15.0;
  }

  final fajrH = dhuhrH - sunAngleTime(method.fajrAngle);
  final sunriseH = dhuhrH - sunAngleTime(0.833);
  final maghribH = dhuhrH + sunAngleTime(0.833);

  final asrAngle = -_r2d(atan(1.0 / (asrFactor + tan(_d2r((city.lat - decl).abs())))));
  final asrH = dhuhrH + sunAngleTime(asrAngle);

  final ishaH = method.ishaMinutes != null
      ? maghribH + method.ishaMinutes! / 60.0
      : dhuhrH + sunAngleTime(method.ishaAngle ?? 17.0);

  DateTime toDt(double h) {
    final totalMin = (h * 60).round();
    return DateTime(date.year, date.month, date.day).add(Duration(minutes: totalMin));
  }

  final raw = [toDt(fajrH), toDt(sunriseH), toDt(dhuhrH), toDt(asrH), toDt(maghribH), toDt(ishaH)];
  if (!manual) return PrayerSchedule(raw[0], raw[1], raw[2], raw[3], raw[4], raw[5]);

  final midnight = DateTime(date.year, date.month, date.day);
  DateTime adjusted(int i) {
    if (manualFixedOn(i)) return midnight.add(Duration(minutes: manualFixedMinutes(i)));
    final o = manualOffset(i);
    return o == 0 ? raw[i] : raw[i].add(Duration(minutes: o));
  }

  return PrayerSchedule(adjusted(0), adjusted(1), adjusted(2), adjusted(3), adjusted(4), adjusted(5));
}

(String name, DateTime time, Duration remaining) nextPrayerInfo(DateTime now, CityLocation city) {
  final today = calculatePrayerTimes(now, city);
  for (final (name, t, _) in today.all) {
    if (name == 'الشروق') continue;
    if (t.isAfter(now)) return (name, t, t.difference(now));
  }
  final tomorrow = calculatePrayerTimes(now.add(const Duration(days: 1)), city);
  return ('الفجر', tomorrow.fajr, tomorrow.fajr.difference(now));
}

String formatTimeAr(DateTime t) {
  final h12 = t.hour == 0 ? 12 : (t.hour > 12 ? t.hour - 12 : t.hour);
  final m = t.minute.toString().padLeft(2, '0');
  final period = t.hour < 12 ? 'ص' : 'م';
  return '${arabicNumber(h12)}:${m.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join()} $period';
}

String formatCountdownAr(Duration d) {
  final totalSec = d.inSeconds.clamp(0, 86400);
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  String p2(int v) => v.toString().padLeft(2, '0').split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
  return '${p2(h)}:${p2(m)}:${p2(s)}';
}

// ---------- صفحة مواقيت الصلاة والقبلة ----------
class PrayerTimesPage extends StatefulWidget {
  const PrayerTimesPage({super.key});

  @override
  State<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends State<PrayerTimesPage> {
  Timer? _tick;
  DateTime _now = DateTime.now();
  bool _liveCompass = false;

  Future<void> _useGps() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) toast(context, 'لم يُمنح إذن الموقع. اختر مدينتك يدويًا أو فعّل الإذن من إعدادات الجهاز');
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) toast(context, 'فعّل خدمة الموقع (GPS) في جهازك ثم أعد المحاولة');
        return;
      }
      if (mounted) toast(context, 'جارٍ تحديد موقعك...');
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 25)),
      );
      await prefs.setBool('useGps', true);
      await prefs.setDouble('gpsLat', p.latitude);
      await prefs.setDouble('gpsLng', p.longitude);
      await prefs.setInt('calcMethod', selectedCity.defaultMethod);
      unawaited(Notify.reschedule());
      tabTick.value++;
      if (mounted) {
        setState(() {});
        toast(context, 'تم تحديد موقعك وتحديث المواقيت');
      }
    } catch (_) {
      if (mounted) toast(context, 'تعذّر تحديد الموقع. حاول مجددًا أو اختر مدينتك يدويًا');
    }
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _pickCity() async {
    var query = '';
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = normalizeAr(query.trim());
          final indices = [
            for (var i = 0; i < kCities.length; i++)
              if (q.isEmpty ||
                  normalizeAr(kCities[i].name).contains(q) ||
                  normalizeAr(kCities[i].country).contains(q))
                i,
          ];
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: TextField(
                      onChanged: (v) => setSheet(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن مدينتك أو بلدك...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: indices.length,
                      itemBuilder: (_, idx) {
                        final ci = indices[idx];
                        final c = kCities[ci];
                        final isSel = !useGps && ci == (prefs.getInt('cityIdx') ?? 0);
                        return ListTile(
                          leading: Icon(Icons.location_city, color: isSel ? kGold : null),
                          title: Text('${c.name}، ${c.country}'),
                          trailing: isSel ? Icon(Icons.check_circle, color: kGreen) : null,
                          onTap: () => Navigator.pop(sheet, ci),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (chosen != null) {
      await prefs.setBool('useGps', false);
      await prefs.setInt('cityIdx', chosen);
      await prefs.setInt('calcMethod', kCities[chosen].defaultMethod);
      unawaited(Notify.reschedule());
      tabTick.value++;
      if (mounted) setState(() {});
    }
  }

  void _openManualTimes() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ManualTimesPage())).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openMethodSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('طريقة الحساب الفلكي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                for (var i = 0; i < kCalcMethods.length; i++)
                  RadioListTile<int>(
                    value: i,
                    groupValue: selectedCalcMethod,
                    title: Text(kCalcMethods[i].name),
                    onChanged: (v) async {
                      if (v == null) return;
                      await prefs.setInt('calcMethod', v);
                      unawaited(Notify.reschedule());
                      setSheet(() {});
                      if (mounted) setState(() {});
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  title: const Text('مذهب العصر الحنفي'),
                  subtitle: const Text('تأخير وقت العصر (ظل المثلين)'),
                  value: isHanafiAsr,
                  onChanged: (v) async {
                    await prefs.setBool('hanafiAsr', v);
                    unawaited(Notify.reschedule());
                    setSheet(() {});
                    if (mounted) setState(() {});
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_calendar, color: kGold),
                  title: const Text('تعديل أوقات الصلاة يدويًا'),
                  subtitle: Text(hasManualAdjustments ? 'يوجد تعديل يدوي مفعّل' : 'تقديم/تأخير بالدقائق أو وقت ثابت لكل صلاة'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () {
                    Navigator.pop(sheet);
                    _openManualTimes();
                  },
                ),
                const Divider(),
                const Text('تعديل التاريخ الهجري (حسب رؤية الهلال)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final off in const [-2, -1, 0, 1, 2])
                      ChoiceChip(
                        label: Text(off == 0 ? '٠' : (off > 0 ? '+${arabicNumber(off)}' : '-${arabicNumber(-off)}')),
                        selected: hijriOffset == off,
                        onSelected: (_) async {
                          await prefs.setInt('hijriOffset', off);
                          tabTick.value++;
                          setSheet(() {});
                          if (mounted) setState(() {});
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final city = selectedCity;
    final schedule = calculatePrayerTimes(_now, city);
    final (nextName, nextTime, remaining) = nextPrayerInfo(_now, city);
    final qibla = qiblaBearing(city.lat, city.lng);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المواقيت والقبلة'),
        actions: [
          IconButton(tooltip: 'تحديد موقعي (GPS)', icon: const Icon(Icons.my_location), onPressed: _useGps),
          IconButton(
            tooltip: 'تنبيهات الصلاة والأذكار',
            icon: Icon(Notify.enabled ? Icons.notifications_active : Icons.notifications_none),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const NotifySettingsPage()))
                .then((_) {
              if (mounted) setState(() {});
            }),
          ),
          IconButton(tooltip: 'تغيير المدينة', icon: const Icon(Icons.location_on_outlined), onPressed: _pickCity),
          IconButton(
            tooltip: 'تعديل المواقيت يدويًا',
            icon: Icon(Icons.edit_calendar, color: hasManualAdjustments ? kGold : null),
            onPressed: _openManualTimes,
          ),
          IconButton(tooltip: 'طريقة الحساب', icon: const Icon(Icons.tune), onPressed: _openMethodSettings),
        ],
      ),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // بطاقة الصلاة القادمة والعد التنازلي
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [kGreen, kDeep]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kGold.withValues(alpha: .55)),
              ),
              child: Column(
                children: [
                  InkWell(
                    onTap: _pickCity,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on, color: kGold, size: 16),
                          const SizedBox(width: 6),
                          Text('${city.name}، ${city.country}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down, color: kGold, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(hijriDateArabic(_now), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 14),
                  Text('الصلاة القادمة: $nextName',
                      style: TextStyle(color: kGold, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(
                    formatCountdownAr(remaining),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  Text('موعدها ${formatTimeAr(nextTime)}', style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // جدول الصلوات اليومي
            Card(
              child: Column(
                children: [
                  for (final (name, t, icon) in schedule.all)
                    ListTile(
                      leading: Icon(icon, color: name == nextName ? kGold : scheme.primary),
                      title: Text(
                        name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: name == nextName ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: name == nextName ? kGreen : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          formatTimeAr(t),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: name == nextName ? Colors.white : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // بطاقة اتجاه القبلة الدقيقة
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.explore, color: scheme.primary),
                        const SizedBox(width: 8),
                        const Text('اتجاه القبلة الشريفة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('بوصلة مباشرة (حسّاس الجهاز)'),
                      subtitle: const Text('أمسك الهاتف أفقيًا حتى يتجه السهم للأعلى'),
                      value: _liveCompass,
                      onChanged: (v) => setState(() => _liveCompass = v),
                    ),
                    const SizedBox(height: 8),
                    if (_liveCompass)
                      StreamBuilder<CompassEvent>(
                        stream: FlutterCompass.events,
                        builder: (_, snap) {
                          final h = snap.data?.heading;
                          if (h == null) {
                            return Column(
                              children: [
                                SizedBox.square(
                                  dimension: 170,
                                  child: CustomPaint(painter: _QiblaDialPainter(qibla, scheme.onSurface)),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  snap.connectionState == ConnectionState.waiting
                                      ? 'جارٍ قراءة الحسّاس...'
                                      : 'حسّاس البوصلة غير متاح في هذا الجهاز',
                                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                                ),
                              ],
                            );
                          }
                          final diff = ((qibla - h + 540) % 360) - 180;
                          final aligned = diff.abs() < 4;
                          return Column(
                            children: [
                              Icon(Icons.arrow_drop_down, size: 30, color: aligned ? kGreen : kGold),
                              SizedBox.square(
                                dimension: 170,
                                child: Transform.rotate(
                                  angle: -h * pi / 180.0,
                                  child: CustomPaint(painter: _QiblaDialPainter(qibla, scheme.onSurface)),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                aligned ? '✓ أنت متجه نحو القبلة' : 'دُر حتى يصبح السهم للأعلى',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: aligned ? kGreen : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    else
                      SizedBox.square(
                        dimension: 170,
                        child: CustomPaint(painter: _QiblaDialPainter(qibla, scheme.onSurface)),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      'زاوية القبلة: ${arabicNumber(qibla.round())}° من الشمال (${compassDirectionAr(qibla)})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'طريقة الحساب: ${kCalcMethods[selectedCalcMethod].name}${hasManualAdjustments ? ' • مع تعديل يدوي' : ''}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QiblaDialPainter extends CustomPainter {
  const _QiblaDialPainter(this.bearingDeg, this.labelColor);
  final double bearingDeg;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 8;

    // الدائرة الخارجية
    canvas.drawCircle(c, r, Paint()..color = kGreen.withValues(alpha: .08));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = kGold,
    );

    // علامات الدرجات
    for (var i = 0; i < 36; i++) {
      final a = i * 10 * pi / 180;
      final isMajor = i % 9 == 0;
      final p1 = c + Offset(sin(a), -cos(a)) * (r - (isMajor ? 12 : 6));
      final p2 = c + Offset(sin(a), -cos(a)) * r;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = isMajor ? 2.2 : 1
          ..color = isMajor ? kGold : labelColor.withValues(alpha: .35),
      );
    }

    // الحروف الاتجاهية
    void drawDir(String txt, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(text: txt, style: TextStyle(color: labelColor, fontSize: 13, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    drawDir('ش', c + Offset(0, -(r - 22)));
    drawDir('ج', c + Offset(0, r - 22));
    drawDir('ق', c + Offset(r - 22, 0));
    drawDir('غ', c + Offset(-(r - 22), 0));

    // سهم القبلة
    final rad = bearingDeg * pi / 180;
    final tip = c + Offset(sin(rad), -cos(rad)) * (r - 28);
    final tail = c - Offset(sin(rad), -cos(rad)) * 24;
    final perp = Offset(cos(rad), sin(rad)) * 9;

    final needle = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(c.dx + perp.dx, c.dy + perp.dy)
      ..lineTo(tail.dx, tail.dy)
      ..lineTo(c.dx - perp.dx, c.dy - perp.dy)
      ..close();

    canvas.drawPath(needle, Paint()..color = kGreen);
    canvas.drawPath(
      needle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = kGold,
    );
    canvas.drawCircle(c, 6, Paint()..color = kGold);
  }

  @override
  bool shouldRepaint(_QiblaDialPainter old) => old.bearingDeg != bearingDeg || old.labelColor != labelColor;
}

// ---------- صفحة تعديل المواقيت يدويًا ----------
class ManualTimesPage extends StatefulWidget {
  const ManualTimesPage({super.key});

  @override
  State<ManualTimesPage> createState() => _ManualTimesPageState();
}

class _ManualTimesPageState extends State<ManualTimesPage> {
  Timer? _debounce;

  @override
  void dispose() {
    // تُطبَّق الجدولة النهائية عند الخروج حتى لو لم ينتهِ المؤقّت
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      unawaited(Notify.reschedule());
    }
    super.dispose();
  }

  /// يؤجّل إعادة جدولة التنبيهات قليلًا كي لا تُعاد مع كل ضغطة زر.
  void _changed() {
    tabTick.value++;
    if (mounted) setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => unawaited(Notify.reschedule()));
  }

  String _offsetLabel(int o) {
    if (o == 0) return 'بدون تعديل';
    return o > 0 ? 'تأخير ${arabicNumber(o)} دقيقة' : 'تقديم ${arabicNumber(-o)} دقيقة';
  }

  Future<void> _setOffset(int i, int v) async {
    await prefs.setInt('adj_off_$i', v.clamp(-kMaxManualOffset, kMaxManualOffset));
    _changed();
  }

  Future<void> _pickFixed(int i, DateTime autoTime) async {
    final cur = prefs.containsKey('adj_fix_$i') ? manualFixedMinutes(i) : autoTime.hour * 60 + autoTime.minute;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
      helpText: 'وقت ${kPrayerLabels[i]}',
    );
    if (t == null) return;
    await prefs.setInt('adj_fix_$i', t.hour * 60 + t.minute);
    _changed();
  }

  Future<void> _toggleFixed(int i, bool on, DateTime autoTime) async {
    if (on && !prefs.containsKey('adj_fix_$i')) {
      await prefs.setInt('adj_fix_$i', autoTime.hour * 60 + autoTime.minute);
    }
    await prefs.setBool('adj_fix_on_$i', on);
    _changed();
  }

  Future<void> _resetAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('إعادة الضبط'),
        content: const Text('سيُلغى كل التعديل اليدوي وتعود المواقيت للحساب التلقائي.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('إعادة الضبط')),
        ],
      ),
    );
    if (ok != true) return;
    await resetManualAdjustments();
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final city = selectedCity;
    final now = DateTime.now();
    final auto = calculatePrayerTimes(now, city, manual: false);
    final fin = calculatePrayerTimes(now, city);
    final autoList = [auto.fajr, auto.sunrise, auto.dhuhr, auto.asr, auto.maghrib, auto.isha];
    final finList = [fin.fajr, fin.sunrise, fin.dhuhr, fin.asr, fin.maghrib, fin.isha];
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تعديل المواقيت يدويًا'),
        actions: [
          IconButton(
            tooltip: 'إعادة الضبط',
            icon: const Icon(Icons.restore),
            onPressed: hasManualAdjustments ? _resetAll : null,
          ),
        ],
      ),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: kGreen.withValues(alpha: .12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'لكل صلاة خياران: تقديم أو تأخير الوقت المحسوب بالدقائق (يتبع التغيّر اليومي للمواقيت)، '
                  'أو تثبيت وقت معيّن يُستخدم كل يوم، مثل مواقيت المسجد أو التقويم المحلي. '
                  'يسري التعديل على الشاشة الرئيسية وتنبيهات الأذان والأذكار.',
                  style: TextStyle(fontSize: 13, color: scheme.onSurface),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < 6; i++) _prayerCard(i, autoList[i], finList[i], scheme),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _prayerCard(int i, DateTime autoT, DateTime finalT, ColorScheme scheme) {
    final fixed = manualFixedOn(i);
    final off = manualOffset(i);
    final modified = fixed || off != 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(kPrayerLabels[i], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                if (modified) Icon(Icons.edit, size: 15, color: kGold),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: modified ? kGreen : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    formatTimeAr(finalT),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: modified ? Colors.white : null,
                    ),
                  ),
                ),
              ],
            ),
            if (modified)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'الوقت التلقائي: ${formatTimeAr(autoT)}',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('تثبيت وقت يدوي'),
              value: fixed,
              onChanged: (v) => _toggleFixed(i, v, autoT),
            ),
            if (fixed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: const Text('الوقت الثابت'),
                trailing: Text(
                  formatTimeAr(DateTime(2024, 1, 1, manualFixedMinutes(i) ~/ 60, manualFixedMinutes(i) % 60)),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                onTap: () => _pickFixed(i, autoT),
              )
            else
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'تقديم دقيقة',
                    icon: const Icon(Icons.remove),
                    onPressed: off > -kMaxManualOffset ? () => _setOffset(i, off - 1) : null,
                  ),
                  Expanded(
                    child: Text(
                      _offsetLabel(off),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600, color: off == 0 ? scheme.onSurfaceVariant : null),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'تأخير دقيقة',
                    icon: const Icon(Icons.add),
                    onPressed: off < kMaxManualOffset ? () => _setOffset(i, off + 1) : null,
                  ),
                  if (off != 0)
                    IconButton(
                      tooltip: 'إلغاء التعديل',
                      icon: const Icon(Icons.close),
                      onPressed: () => _setOffset(i, 0),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
