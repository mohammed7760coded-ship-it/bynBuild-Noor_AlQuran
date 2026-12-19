import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'quran_page.dart';

// ---------- حالة الختمة المخزّنة ----------
bool get hasActiveKhatmah => prefs.getBool('kh_active') ?? false;
int get khatmahDays => prefs.getInt('kh_days') ?? 30;
int get khatmahPage => (prefs.getInt('kh_page') ?? 1).clamp(1, quran.totalPagesCount + 1);
int get khatmahCompletedCount => prefs.getInt('kh_done_total') ?? 0;
int get khatmahStreak => prefs.getInt('kh_streak') ?? 0;

int get khatmahPagesPerDay => max(1, (quran.totalPagesCount / khatmahDays).ceil());
int get khatmahReadPages => (khatmahPage - 1).clamp(0, quran.totalPagesCount);
double get khatmahProgress => khatmahReadPages / quran.totalPagesCount;

String _todayKey() {
  final n = DateTime.now();
  return '${n.year}-${n.month}-${n.day}';
}

bool get isTodayWirdDone => prefs.getString('kh_last_day') == _todayKey();

Future<void> startKhatmah(int days) async {
  await prefs.setBool('kh_active', true);
  await prefs.setInt('kh_days', days.clamp(1, 365));
  await prefs.setInt('kh_page', 1);
  await prefs.remove('kh_last_day');
  tabTick.value++;
}

Future<bool> completeTodayWird() async {
  final next = khatmahPage + khatmahPagesPerDay;
  final today = _todayKey();
  final lastDay = prefs.getString('kh_last_day');

  if (lastDay != today) {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yKey = '${yesterday.year}-${yesterday.month}-${yesterday.day}';
    final newStreak = lastDay == yKey ? khatmahStreak + 1 : 1;
    await prefs.setInt('kh_streak', newStreak);
    await prefs.setString('kh_last_day', today);
  }

  if (next > quran.totalPagesCount) {
    await prefs.setInt('kh_page', quran.totalPagesCount + 1);
    await prefs.setInt('kh_done_total', khatmahCompletedCount + 1);
    tabTick.value++;
    return true; // اكتملت الختمة!
  } else {
    await prefs.setInt('kh_page', next);
    tabTick.value++;
    return false;
  }
}

String pageRangeSummary(int startPage, int endPage) {
  final sPage = startPage.clamp(1, quran.totalPagesCount);
  final ePage = endPage.clamp(1, quran.totalPagesCount);
  final startData = quran.getPageData(sPage);
  final endData = quran.getPageData(ePage);
  String surahAt(List<dynamic> d, {bool last = false}) {
    if (d.isEmpty) return '';
    final m = (last ? d.last : d.first) as Map;
    final s = (m['surah'] as num?)?.toInt() ?? 1;
    return quran.getSurahNameArabic(s);
  }

  final sName = surahAt(startData);
  final eName = surahAt(endData, last: true);
  if (sName == eName) return 'سورة $sName';
  return 'من سورة $sName إلى سورة $eName';
}

const _khatmahDua = '''اللَّهُمَّ ارْحَمْنِي بِالْقُرْآنِ وَاجْعَلْهُ لِي إِمَامًا وَنُورًا وَهُدًى وَرَحْمَةً.
اللَّهُمَّ ذَكِّرْنِي مِنْهُ مَا نَسِيتُ، وَعَلِّمْنِي مِنْهُ مَا جَهِلْتُ، وَارْزُقْنِي تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ، وَاجْعَلْهُ لِي حُجَّةً يَا رَبَّ الْعَالَمِينَ.
اللَّهُمَّ أَصْلِحْ لِي دِينِي الَّذِي هُوَ عِصْمَةُ أَمْرِي، وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي، وَأَصْلِحْ لِي آخِرَتِي الَّتِي فِيهَا مَعَادِي، وَاجْعَلِ الْحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ، وَاجْعَلِ الْمَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ.
اللَّهُمَّ اجْعَلْ خَيْرَ عُمُرِي آخِرَهُ، وَخَيْرَ عَمَلِي خَوَاتِيمَهُ، وَخَيْرَ أَيَّامِي يَوْمَ أَلْقَاكَ فِيهِ.
اللَّهُمَّ إِنِّي أَسْأَلُكَ عِيشَةً هَنِيَّةً، وَمِيتَةً سَوِيَّةً، وَمَرَدًّا غَيْرَ مُخْزٍ وَلَا فَاضِحٍ.
اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ الْمَسْأَلَةِ، وَخَيْرَ الدُّعَاءِ، وَخَيْرَ النَّجَاحِ، وَخَيْرَ الْعِلْمِ، وَخَيْرَ الْعَمَلِ، وَخَيْرَ الثَّوَابِ، وَخَيْرَ الْحَيَاةِ، وَخَيْرَ الْمَمَاتِ، وَثَبِّتْنِي وَثَقِّلْ مَوَازِينِي، وَحَقِّقْ إِيمَانِي، وَارْفَعْ دَرَجَتِي، وَتَقَبَّلْ صَلَاتِي، وَاغْفِرْ خَطِيئَاتِي، وَأَسْأَلُكَ الْعُلَا مِنَ الْجَنَّةِ.
اللَّهُمَّ أَحْسِنْ عَاقِبَتَنَا فِي الْأُمُورِ كُلِّهَا، وَأَجِرْنَا مِنْ خِزْيِ الدُّنْيَا وَعَذَابِ الْآخِرَةِ.
اللَّهُمَّ اقْسِمْ لَنَا مِنْ خَشْيَتِكَ مَا تَحُولُ بِهِ بَيْنَنَا وَبَيْنَ مَعْصِيَتِكَ، وَمِنْ طَاعَتِكَ مَا تُبَلِّغُنَا بِهِ جَنَّتَكَ، وَمِنَ الْيَقِينِ مَا تُهَوِّنُ بِهِ عَلَيْنَا مَصَائِبَ الدُّنْيَا.
رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ، وَصَلَّى اللَّهُ عَلَى سَيِّدِنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ أَجْمَعِينَ.''';

class KhatmahPage extends StatefulWidget {
  const KhatmahPage({super.key});

  @override
  State<KhatmahPage> createState() => _KhatmahPageState();
}

class _KhatmahPageState extends State<KhatmahPage> {
  Future<int?> _askCustomDays() async {
    final c = TextEditingController(text: '40');
    final days = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('خطة ختمة مخصصة'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'عدد الأيام (١ - ٣٦٥)',
            hintText: 'مثال: ٤٠ يومًا',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final v = parseArInt(c.text);
              if (v != null && v >= 1 && v <= 365) {
                Navigator.pop(d, v);
              }
            },
            child: const Text('بدء الخطة'),
          ),
        ],
      ),
    );
    c.dispose();
    return days;
  }

  /// تم إصلاح مشكلة عدم السحب للأعلى عبر تفعيل isScrollControlled + SingleChildScrollView
  Future<void> _pickPlan() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('اختر خطة الختمة',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                for (final (days, title, sub) in [
                  (7, 'ختمة أسبوعية (٧ أيام)', 'حوالي ٨٧ صفحة يوميًا'),
                  (15, 'ختمة نصف شهرية (١٥ يومًا)', 'حوالي ٤١ صفحة يوميًا'),
                  (30, 'ختمة شهرية (٣٠ يومًا)', '٢١ صفحة يوميًا (جزء واحد)'),
                  (60, 'ختمة هادئة (٦٠ يومًا)', '١١ صفحة يوميًا (نصف جزء)'),
                  (90, 'ختمة ميسّرة (٩٠ يومًا)', '٧ صفحات يوميًا'),
                  (120, 'ختمة بتدبّر (١٢٠ يومًا)', '٦ صفحات يوميًا'),
                ])
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: kGreen,
                        foregroundColor: kGold,
                        child: Text(arabicNumber(days), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(sub),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.pop(sheet, days),
                    ),
                  ),
                const SizedBox(height: 6),
                Card(
                  color: kGold.withValues(alpha: .14),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: kGold,
                      foregroundColor: kDeep,
                      child: Icon(Icons.edit_calendar),
                    ),
                    title: const Text('خطة مخصصة (تحديد عدد الأيام)', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('اختر أي مدة تناسبك وسيُحسب الورد تلقائيًا'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.pop(sheet, -1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen == null) return;
    final days = chosen == -1 ? await _askCustomDays() : chosen;
    if (days != null) {
      await startKhatmah(days);
      if (mounted) {
        setState(() {});
        toast(context, 'تم بدء خطة ختمة ${arabicNumber(days)} يومًا');
      }
    }
  }

  void _showKhatmahDua() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('دعاء ختم القرآن الكريم',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      tooltip: 'نسخ الدعاء',
                      icon: const Icon(Icons.copy),
                      onPressed: () async {
                        await Clipboard.setData(const ClipboardData(text: _khatmahDua));
                        if (sheet.mounted) Navigator.pop(sheet);
                        if (mounted) toast(context, 'تم نسخ دعاء ختم القرآن');
                      },
                    ),
                  ],
                ),
              ),
              const Divider(),
              const Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(18, 8, 18, 24),
                  child: Text(
                    _khatmahDua,
                    textAlign: TextAlign.justify,
                    style: TextStyle(fontSize: 19, height: 2.0),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _markDone() async {
    haptic(strong: true);
    final finished = await completeTodayWird();
    if (!mounted) return;
    setState(() {});
    if (finished) {
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('مبارك إتمام الختمة! 🎉'),
          content: const Text(
            'تقبّل الله منك وجعل القرآن العظيم ربيع قلبك ونور صدرك. يمكنك قراءة دعاء ختم القرآن أو بدء ختمة جديدة في أي وقت.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(d);
                _showKhatmahDua();
              },
              child: const Text('دعاء الختم'),
            ),
            FilledButton(onPressed: () => Navigator.pop(d), child: const Text('آمين')),
          ],
        ),
      );
    } else {
      toast(context, 'أحسنت! تم تسجيل إتمام ورد اليوم');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = hasActiveKhatmah;
    final doneAll = khatmahPage > quran.totalPagesCount;
    final wirdStart = khatmahPage.clamp(1, quran.totalPagesCount);
    final wirdEnd = min(wirdStart + khatmahPagesPerDay - 1, quran.totalPagesCount);
    final remainingDays = doneAll ? 0 : ((quran.totalPagesCount - khatmahReadPages) / khatmahPagesPerDay).ceil();

    return Scaffold(
      appBar: AppBar(
        title: const Text('خطة الختمة الذكية'),
        actions: [
          IconButton(
            tooltip: 'دعاء ختم القرآن',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: _showKhatmahDua,
          ),
          if (active)
            IconButton(
              tooltip: 'تغيير الخطة',
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: _pickPlan,
            ),
        ],
      ),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // بطاقة التقدم الرئيسية
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [kGreen, kDeep]),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: kGold.withValues(alpha: .55)),
              ),
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 150,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: active ? khatmahProgress : 0,
                          strokeWidth: 12,
                          color: kGold,
                          backgroundColor: Colors.white12,
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${arabicNumber((khatmahProgress * 100).round())}٪',
                                style: const TextStyle(color: kGold, fontSize: 32, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${arabicNumber(khatmahReadPages)} / ٦٠٤ ص',
                                style: const TextStyle(color: Colors.white70, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!active) ...[
                    const Text(
                      'ابدأ ختمتك للقرآن الكريم بخطة يومية ميسّرة',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: kDeep),
                      onPressed: _pickPlan,
                      icon: const Icon(Icons.rocket_launch),
                      label: const Text('اختر خطة الختمة الآن', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ] else if (doneAll) ...[
                    const Text('أتممت هذه الختمة بحمد الله! 🎉',
                        style: TextStyle(color: kGold, fontSize: 19, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: kDeep),
                      onPressed: _pickPlan,
                      icon: const Icon(Icons.refresh),
                      label: const Text('بدء ختمة جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ] else ...[
                    Text(
                      'ورد اليوم: من صفحة ${arabicNumber(wirdStart)} إلى ${arabicNumber(wirdEnd)}',
                      style: const TextStyle(color: kGold, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pageRangeSummary(wirdStart, wirdEnd),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: kDeep),
                            onPressed: () => openMushafPage(context, wirdStart),
                            icon: const Icon(Icons.menu_book),
                            label: const Text('اقرأ الورد', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: kGold),
                            ),
                            onPressed: _markDone,
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('أتممت الورد'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // بطاقات الإحصائيات
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        children: [
                          Icon(Icons.local_fire_department, color: Colors.orange.shade700),
                          const SizedBox(height: 6),
                          Text(arabicNumber(khatmahStreak),
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          const Text('أيام متتالية', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        children: [
                          Icon(Icons.emoji_events, color: scheme.primary),
                          const SizedBox(height: 6),
                          Text(arabicNumber(khatmahCompletedCount),
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          const Text('ختمات مكتملة', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        children: [
                          Icon(Icons.calendar_today, color: scheme.primary),
                          const SizedBox(height: 6),
                          Text(arabicNumber(active ? remainingDays : 0),
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          const Text('أيام متبقية', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: kGreen,
                  foregroundColor: kGold,
                  child: Icon(Icons.auto_awesome),
                ),
                title: const Text('دعاء ختم القرآن الكريم', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('اقرأه أو انسخه عند إتمام الختمة'),
                trailing: const Icon(Icons.chevron_left),
                onTap: _showKhatmahDua,
              ),
            ),
            if (active && !doneAll) ...[
              const SizedBox(height: 6),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('تعديل الصفحة الحالية يدويًا'),
                  subtitle: Text('أنت الآن عند الصفحة ${arabicNumber(wirdStart)} من ٦٠٤'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () async {
                    final c = TextEditingController(text: '$wirdStart');
                    final p = await showDialog<int>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: const Text('الصفحة الحالية (١ - ٦٠٤)'),
                        content: TextField(
                          controller: c,
                          keyboardType: TextInputType.number,
                          autofocus: true,
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
                          FilledButton(onPressed: () => Navigator.pop(d, parseArInt(c.text)), child: const Text('حفظ')),
                        ],
                      ),
                    );
                    c.dispose();
                    if (p != null && p >= 1 && p <= quran.totalPagesCount) {
                      await prefs.setInt('kh_page', p);
                      tabTick.value++;
                      if (mounted) setState(() {});
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
