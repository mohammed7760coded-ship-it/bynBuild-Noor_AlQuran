import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;

import 'audio.dart';
import 'hifz.dart';
import 'khatmah.dart';
import 'main.dart';
import 'names.dart';
import 'notify.dart';
import 'prayer_times.dart';
import 'quran_page.dart';
import 'stories.dart';
import 'surah_stories.dart';

// آيات مختارة تتغير يوميًا
const _daily = <(int, int)>[
  (2, 255), (2, 286), (3, 139), (94, 6), (65, 3), (13, 28), (2, 152), (39, 53), (20, 46), (93, 3),
  (2, 186), (29, 69), (3, 159), (12, 87), (40, 60), (2, 153), (8, 46), (17, 80), (25, 74), (59, 22),
  (3, 8), (14, 7), (16, 128), (33, 41), (18, 46), (24, 35), (55, 13), (57, 4), (67, 2), (112, 1),
];

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.onGo});
  final void Function(int) onGo;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Timer? _tick;
  DateTime _now = DateTime.now();
  bool _showDailyTr = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: tabTick,
        builder: (context, _, __) {
          final scheme = Theme.of(context).colorScheme;
          final day = _now.difference(DateTime(2024)).inDays;
          final (s, a) = _daily[day % _daily.length];
          final lastSurah = prefs.getInt('lastSurah');
          final lastAyah = prefs.getInt('lastAyah') ?? 1;
          final h = _now.hour;
          final greeting = h < 12 ? 'صباح الخير' : (h < 18 ? 'نهارك سعيد' : 'مساء الخير');

          final city = selectedCity;
          final (nextName, nextTime, remaining) = nextPrayerInfo(_now, city);
          final hifzAyahs = HifzStore.totalMemorizedAyahs();
          final hifzMastered = HifzStore.masteredSurahsCount();

          Widget stat(IconData i, String v, String l, {VoidCallback? onTap}) => Expanded(
                child: Card(
                  margin: EdgeInsets.zero,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                      child: Column(children: [
                        Icon(i, color: scheme.primary),
                        const SizedBox(height: 6),
                        Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
              );

          Widget quickTile(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: scheme.primary, size: 26),
                        const SizedBox(height: 8),
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
              );

          return Scaffold(
            appBar: AppBar(
              title: const Text('نور القرآن'),
              actions: [
                IconButton(
                  tooltip: 'بحث في الآيات',
                  icon: const Icon(Icons.search),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const VerseSearchPage()))
                      .then((_) => tabTick.value++),
                ),
                IconButton(
                  tooltip: 'الإعدادات',
                  icon: const Icon(Icons.settings),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const SettingsPage()))
                      .then((_) => tabTick.value++),
                ),
              ],
            ),
            body: Centered(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                children: [
                  // بطاقة آية اليوم والتاريخ الهجري
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [kGreen, kDeep]),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kGold.withValues(alpha: .45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('$greeting 🌙',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kGold, fontSize: 20, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(hijriDateArabic(_now),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text('آية اليوم', style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(cleanVerse(s, a),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontFamily: kQuranFont, color: Colors.white, fontSize: 25, height: 1.9)),
                        ),
                        if (_showDailyTr) ...[
                          const SizedBox(height: 8),
                          Text(
                            quran.getVerseTranslation(s, a),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text('سورة ${quran.getSurahNameArabic(s)} • الآية ${arabicNumber(a)}',
                                  style: const TextStyle(color: kGold)),
                            ),
                            IconButton(
                              tooltip: 'ترجمة الآية',
                              color: _showDailyTr ? kGold : Colors.white,
                              icon: const Icon(Icons.translate, size: 20),
                              onPressed: () => setState(() => _showDailyTr = !_showDailyTr),
                            ),
                            IconButton(
                              tooltip: 'نسخ',
                              color: Colors.white,
                              icon: const Icon(Icons.copy, size: 20),
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: ayahShareText(s, a)));
                                if (context.mounted) toast(context, 'تم نسخ الآية');
                              },
                            ),
                            IconButton(
                              tooltip: 'قراءة السورة',
                              color: Colors.white,
                              icon: const Icon(Icons.open_in_new, size: 20),
                              onPressed: () => openSurah(context, s, a).then((_) => tabTick.value++),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // شريط الصلاة القادمة
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: kGreen,
                        foregroundColor: kGold,
                        child: Icon(Icons.mosque),
                      ),
                      title: Text('الصلاة القادمة: $nextName (${formatTimeAr(nextTime)})',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${city.name} • متبقي ${formatCountdownAr(remaining)}'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => widget.onGo(2),
                    ),
                  ),

                  // بطاقة مركز الحفظ والمراجعة الذكي
                  Card(
                    color: kGreen.withValues(alpha: .14),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: kGreen,
                        foregroundColor: kGold,
                        child: Icon(Icons.psychology),
                      ),
                      title: const Text('مركز الحفظ والمراجعة الذكي', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        hifzAyahs > 0
                            ? 'حفظت ${arabicNumber(hifzAyahs)} آية • ${arabicNumber(hifzMastered)} سورة متقنة • مراجعة بالتكرار المتباعد'
                            : 'تكرار وربط صوتي ومراجعة بالتكرار المتباعد',
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const HifzHubPage()))
                          .then((_) => tabTick.value++),
                    ),
                  ),

                  // بطاقة متابعة الختمة الذكية
                  Card(
                    color: scheme.secondaryContainer.withValues(alpha: .55),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: kGold,
                        foregroundColor: kDeep,
                        child: Icon(Icons.auto_graph),
                      ),
                      title: Text(
                        hasActiveKhatmah
                            ? 'خطة الختمة • ${arabicNumber((khatmahProgress * 100).round())}٪'
                            : 'ابدأ خطة الختمة الذكية',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        hasActiveKhatmah
                            ? 'تمت قراءة ${arabicNumber(khatmahReadPages)} من ٦٠٤ صفحة • سلسلة ${arabicNumber(khatmahStreak)} أيام'
                            : 'اختر خطة (٧، ١٥، ٣٠، ٦٠، ٩٠ يومًا أو مخصصة) ودعاء الختم',
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const KhatmahPage()))
                          .then((_) => tabTick.value++),
                    ),
                  ),

                  if (lastSurah != null)
                    Card(
                      color: scheme.primaryContainer,
                      child: ListTile(
                        leading: const Icon(Icons.auto_stories),
                        title: const Text('تابع القراءة', style: TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('سورة ${quran.getSurahNameArabic(lastSurah)} - الآية ${arabicNumber(lastAyah)}'),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => openSurah(context, lastSurah, lastAyah).then((_) => tabTick.value++),
                      ),
                    ),

                  const SizedBox(height: 8),
                  // الإحصائيات السريعة
                  Row(children: [
                    stat(Icons.touch_app, arabicNumber(prefs.getInt('total') ?? 0), 'التسبيح', onTap: () => widget.onGo(4)),
                    const SizedBox(width: 8),
                    stat(Icons.bookmarks, arabicNumber(bookmarks.length), 'المرجعيات',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const BookmarksPage()))
                            .then((_) => tabTick.value++)),
                    const SizedBox(width: 8),
                    stat(Icons.edit_note, arabicNumber(noteKeys.length), 'خواطري',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const BookmarksPage()))
                            .then((_) => tabTick.value++)),
                  ]),
                  const SizedBox(height: 12),

                  // شبكة الوصول السريع للمكتبة الشاملة
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.38,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      quickTile(Icons.auto_stories, 'قصص الأنبياء', '٢٥ نبيًا بفصول مفصّلة وعِبر', () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StoriesPage()));
                      }),
                      quickTile(Icons.menu_book, 'قصص السور', '١١٤ سورة وأسباب النزول', () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SurahStoriesPage()));
                      }),
                      quickTile(Icons.wb_sunny, 'مكتبة الأذكار والأدعية', '٢١ قسمًا + المفضلة وأدعيتي', () => widget.onGo(3)),
                      quickTile(Icons.stars, 'أسماء الله الحسنى', '٩٩ اسمًا مع معانيها', () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NamesPage()));
                      }),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  double _font = (prefs.getDouble('fontSize') ?? 26).clamp(20.0, 48.0);

  Future<void> _wipe() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مسح البيانات'),
        content: const Text('سيتم حذف المرجعيات والخواطر وخطة الختمة وسجل الحفظ وموضع القراءة والإعدادات. هل أنت متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('مسح')),
        ],
      ),
    );
    if (ok != true) return;
    await QuranAudio.I.stop();
    await prefs.clear();
    await Notify.reschedule();
    try {
      final docs = await getApplicationDocumentsDirectory();
      for (final sub in const ['audio', 'tafsir']) {
        final dir = Directory('${docs.path}/$sub');
        if (dir.existsSync()) await dir.delete(recursive: true);
      }
    } catch (_) {}
    themeMode.value = ThemeMode.system;
    if (mounted) {
      setState(() => _font = 26);
      toast(context, 'تم مسح البيانات');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: Centered(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('المظهر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeMode,
                builder: (_, m, __) => SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('تلقائي')),
                    ButtonSegment(value: ThemeMode.light, label: Text('فاتح')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('داكن')),
                  ],
                  selected: {m},
                  onSelectionChanged: (v) {
                    themeMode.value = v.first;
                    prefs.setInt('theme', v.first.index);
                  },
                ),
              ),
              const SizedBox(height: 24),
              const Text('حجم خط القرآن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Slider(
                value: _font,
                min: 20,
                max: 48,
                divisions: 14,
                label: arabicNumber(_font.round()),
                onChanged: (v) => setState(() => _font = v),
                onChangeEnd: (v) => prefs.setDouble('fontSize', v),
              ),
              Text(cleanVerse(1, 2),
                  textAlign: TextAlign.center, style: TextStyle(fontFamily: kQuranFont, fontSize: _font, height: 2)),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('الاهتزاز عند التسبيح والأذكار'),
                value: prefs.getBool('haptic') ?? true,
                onChanged: (v) => setState(() => prefs.setBool('haptic', v)),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.record_voice_over),
                title: const Text('القارئ'),
                subtitle: Text(currentReciterDisplayName),
                trailing: const Icon(Icons.chevron_left),
                onTap: () async {
                  await pickReciter(context);
                  if (mounted) setState(() {});
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('تنبيهات الصلاة والأذان'),
                subtitle: Text(Notify.enabled ? 'مفعّلة' : 'غير مفعّلة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotifySettingsPage()));
                  if (mounted) setState(() {});
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('مسح كل البيانات'),
                onTap: _wipe,
              ),
              const SizedBox(height: 16),
              const Center(child: Text('نور القرآن • النسخة ٣.١ المتكاملة', style: TextStyle(fontSize: 12))),
            ],
          ),
        ),
      );
}
