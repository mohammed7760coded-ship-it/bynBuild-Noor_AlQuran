import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'quran_page.dart';
import 'reader.dart';

// ---------- متتبع الحفظ والمراجعة بالتكرار المتباعد (Spaced Repetition) ----------
class HifzRecord {
  const HifzRecord({
    required this.surah,
    required this.status, // 0: لم يبدأ، 1: قيد الحفظ، 2: يحتاج مراجعة، 3: متقن
    required this.memorizedAyahs,
    required this.level, // مستوى التثبيت 0..5 (1, 3, 7, 14, 30, 60 يوم)
    this.nextReview,
  });

  final int surah;
  final int status;
  final int memorizedAyahs;
  final int level;
  final DateTime? nextReview;

  bool get isDue {
    if (status == 0) return false;
    if (status == 2) return true;
    if (nextReview == null) return false;
    return !nextReview!.isAfter(DateTime.now());
  }

  Map<String, dynamic> toJson() => {
        'st': status,
        'ay': memorizedAyahs,
        'lv': level,
        'nr': nextReview?.toIso8601String(),
      };

  static HifzRecord fromJson(int surah, Map<String, dynamic> m) => HifzRecord(
        surah: surah,
        status: ((m['st'] as num?)?.toInt() ?? 0).clamp(0, 3),
        memorizedAyahs: (m['ay'] as num?)?.toInt() ?? 0,
        level: ((m['lv'] as num?)?.toInt() ?? 0).clamp(0, 5),
        nextReview: m['nr'] != null ? DateTime.tryParse(m['nr'] as String) : null,
      );
}

const _srIntervals = [1, 3, 7, 14, 30, 60];

class HifzStore {
  static Map<int, HifzRecord> loadAll() {
    final raw = prefs.getString('hifz_db');
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final out = <int, HifzRecord>{};
      map.forEach((k, v) {
        final s = int.tryParse(k);
        if (s != null && v is Map) {
          out[s] = HifzRecord.fromJson(s, Map<String, dynamic>.from(v));
        }
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveAll(Map<int, HifzRecord> map) async {
    final enc = <String, dynamic>{};
    map.forEach((k, v) {
      if (v.status > 0 || v.memorizedAyahs > 0) enc['$k'] = v.toJson();
    });
    await prefs.setString('hifz_db', jsonEncode(enc));
    tabTick.value++;
  }

  static Future<void> updateSurah(int surah, {required int status, int? memorizedAyahs, int? level}) async {
    final all = loadAll();
    final total = quran.getVerseCount(surah);
    final old = all[surah];
    final ayahs = (memorizedAyahs ?? (status == 3 ? total : (old?.memorizedAyahs ?? 0))).clamp(0, total);
    final lv = (level ?? old?.level ?? 0).clamp(0, _srIntervals.length - 1);
    final next = status == 0 ? null : DateTime.now().add(Duration(days: _srIntervals[lv]));
    all[surah] = HifzRecord(surah: surah, status: status, memorizedAyahs: ayahs, level: lv, nextReview: next);
    await _saveAll(all);
  }

  static Future<void> markReviewed(int surah, {required bool passed, int? testedAyahs}) async {
    final all = loadAll();
    final total = quran.getVerseCount(surah);
    final fallbackAyahs = (testedAyahs ?? total).clamp(1, total);
    final old = all[surah] ?? HifzRecord(surah: surah, status: 1, memorizedAyahs: fallbackAyahs, level: 0);
    final effectiveAyahs = max(old.memorizedAyahs, testedAyahs ?? old.memorizedAyahs).clamp(1, total);
    final nextLevel = passed ? min(old.level + 1, _srIntervals.length - 1) : 0;
    final nextStatus = passed ? (effectiveAyahs >= total ? 3 : 1) : 2;
    all[surah] = HifzRecord(
      surah: surah,
      status: nextStatus,
      memorizedAyahs: effectiveAyahs,
      level: nextLevel,
      nextReview: DateTime.now().add(Duration(days: _srIntervals[nextLevel])),
    );
    await _saveAll(all);
  }

  static int totalMemorizedAyahs() {
    var sum = 0;
    for (final r in loadAll().values) {
      sum += r.memorizedAyahs;
    }
    return sum;
  }

  static int masteredSurahsCount() => loadAll().values.where((r) => r.status == 3).length;
}

// ---------- شاشة مركز الحفظ والمراجعة الذكي ----------
class HifzHubPage extends StatefulWidget {
  const HifzHubPage({super.key});

  @override
  State<HifzHubPage> createState() => _HifzHubPageState();
}

class _HifzHubPageState extends State<HifzHubPage> {
  int _filter = 0; // 0: الكل، 1: مستحق للمراجعة، 2: قيد الحفظ، 3: متقن
  String _search = '';

  static const _statusNames = ['لم يبدأ', 'قيد الحفظ', 'يحتاج مراجعة', 'متقن'];
  static const _statusColors = [Colors.grey, Colors.blue, Colors.orange, kGreen];

  Future<void> _editSurah(int surah, HifzRecord? rec) async {
    final total = quran.getVerseCount(surah);
    var status = rec?.status ?? 1;
    var ayahs = (rec?.memorizedAyahs ?? total).toDouble();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'حفظ سورة ${quran.getSurahNameArabic(surah)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text('مستوى الحفظ:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < 4; i++)
                      ChoiceChip(
                        label: Text(_statusNames[i]),
                        selected: status == i,
                        onSelected: (_) => setSheet(() {
                          status = i;
                          if (i == 3) ayahs = total.toDouble();
                          if (i == 0) ayahs = 0;
                        }),
                      ),
                  ],
                ),
                if (status > 0) ...[
                  const SizedBox(height: 14),
                  Text(
                    'عدد الآيات المحفوظة: ${arabicNumber(ayahs.round())} من ${arabicNumber(total)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Slider(
                    value: ayahs.clamp(0, total.toDouble()),
                    min: 0,
                    max: total.toDouble(),
                    divisions: total > 1 ? total : 1,
                    onChanged: (v) => setSheet(() => ayahs = v),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(sheet, true),
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ التقدم'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (ok == true) {
      await HifzStore.updateSurah(surah, status: status, memorizedAyahs: ayahs.round());
      if (mounted) {
        setState(() {});
        toast(context, 'تم تحديث سجل الحفظ لسورة ${quran.getSurahNameArabic(surah)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = HifzStore.loadAll();
    final totalAyahs = HifzStore.totalMemorizedAyahs();
    final mastered = HifzStore.masteredSurahsCount();
    final dueList = all.values.where((r) => r.isDue).toList();
    final pct = totalAyahs / quran.totalVerseCount;
    final qNorm = normalizeAr(_search.trim());

    final surahs = [
      for (var s = 1; s <= 114; s++)
        if (qNorm.isEmpty || normalizeAr(quran.getSurahNameArabic(s)).contains(qNorm))
          if (_filter == 0 ||
              (_filter == 1 && (all[s]?.isDue ?? false)) ||
              (_filter == 2 && (all[s]?.status == 1)) ||
              (_filter == 3 && (all[s]?.status == 3)))
            s,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('مركز الحفظ والمراجعة الذكي')),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // بطاقة التقدم العام في حفظ القرآن
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [kGreen, kDeep]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kGold.withValues(alpha: .55)),
              ),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 96,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: pct.clamp(0.0, 1.0),
                          strokeWidth: 9,
                          color: kGold,
                          backgroundColor: Colors.white12,
                        ),
                        Center(
                          child: Text(
                            '${arabicNumber((pct * 100).round())}٪',
                            style: const TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('تقدّمك في حفظ كتاب الله',
                            style: TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(
                          '${arabicNumber(totalAyahs)} من ${arabicNumber(quran.totalVerseCount)} آية',
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                        ),
                        Text(
                          'سور متقنة: ${arabicNumber(mastered)} • مستحق للمراجعة: ${arabicNumber(dueList.length)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // قسم المراجعة المستحقة اليوم (التكرار المتباعد)
            if (dueList.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text('🔔 سور مستحقة للمراجعة اليوم (التكرار المتباعد)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
              for (final r in dueList.take(5))
                Card(
                  color: Colors.orange.withValues(alpha: .12),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      child: Icon(Icons.replay),
                    ),
                    title: Text('سورة ${quran.getSurahNameArabic(r.surah)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('المستوى ${arabicNumber(r.level + 1)} • ${arabicNumber(r.memorizedAyahs)} آية'),
                    trailing: IconButton(
                      tooltip: 'تمت المراجعة بنجاح',
                      icon: const Icon(Icons.check_circle, color: kGreen),
                      onPressed: () async {
                        await HifzStore.markReviewed(r.surah, passed: true);
                        if (mounted) {
                          setState(() {});
                          toast(context, 'أحسنت! تم جدولة المراجعة القادمة تلقائيًا');
                        }
                      },
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => SurahPage(surah: r.surah, initialHifz: true)),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],

            // البحث والفلترة
            TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final (idx, label) in [
                  (0, 'الكل (١١٤)'),
                  (1, 'للمراجعة (${arabicNumber(dueList.length)})'),
                  (2, 'قيد الحفظ'),
                  (3, 'متقنة (${arabicNumber(mastered)})'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == idx,
                    onSelected: (_) => setState(() => _filter = idx),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // قائمة السور مع سجل الحفظ
            for (final s in surahs) ...[
              Builder(builder: (_) {
                final rec = all[s];
                final total = quran.getVerseCount(s);
                final st = rec?.status ?? 0;
                final ay = rec?.memorizedAyahs ?? 0;
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _statusColors[st].withValues(alpha: .18),
                      foregroundColor: _statusColors[st],
                      child: Text(arabicNumber(s), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                    title: Text('سورة ${quran.getSurahNameArabic(s)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      st == 0
                          ? '${arabicNumber(total)} آية • اضغط لتسجيل الحفظ'
                          : '${_statusNames[st]} • ${arabicNumber(ay)}/${arabicNumber(total)} آية',
                    ),
                    trailing: IconButton(
                      tooltip: 'افتح بوضع الحفظ',
                      icon: const Icon(Icons.psychology_outlined, color: kGreen),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => SurahPage(surah: s, initialHifz: true)),
                      ),
                    ),
                    onTap: () => _editSurah(s, rec),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
