import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'quran_page.dart';
import 'reader.dart';
import 'recite.dart';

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
  static List<Color> get _statusColors => [Colors.grey, Colors.blue, Colors.orange, kGreen];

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
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheet, false);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => HifzQuizPage(
                                surah: surah,
                                fromAyah: 1,
                                toAyah: max(1, ayahs.round()),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.quiz_outlined),
                        label: const Text('اختبر تسميعك'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(sheet, true),
                        icon: const Icon(Icons.save),
                        label: const Text('حفظ التقدم'),
                      ),
                    ),
                  ],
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
      appBar: AppBar(
        title: const Text('مركز الحفظ والمراجعة الذكي'),
        actions: [
          IconButton(
            tooltip: 'تسميع صوتي',
            icon: const Icon(Icons.mic),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReciteSetupPage())),
          ),
        ],
      ),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // بطاقة التقدم العام في حفظ القرآن
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [kGreen, kDeep]),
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
                            style: TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.bold),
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
                        Text('تقدّمك في حفظ كتاب الله',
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
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'اختبار تسميع',
                          icon: Icon(Icons.quiz, color: kGreen),
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute(
                                builder: (_) => HifzQuizPage(
                                  surah: r.surah,
                                  fromAyah: 1,
                                  toAyah: max(1, r.memorizedAyahs),
                                ),
                              ))
                              .then((_) => setState(() {})),
                        ),
                        IconButton(
                          tooltip: 'تمت المراجعة بنجاح',
                          icon: Icon(Icons.check_circle, color: kGreen),
                          onPressed: () async {
                            await HifzStore.markReviewed(r.surah, passed: true);
                            if (mounted) {
                              setState(() {});
                              toast(context, 'أحسنت! تم جدولة المراجعة القادمة تلقائيًا');
                            }
                          },
                        ),
                      ],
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
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'افتح بوضع الحفظ',
                          icon: Icon(Icons.psychology_outlined, color: kGreen),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => SurahPage(surah: s, initialHifz: true)),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تسميع صوتي',
                          icon: Icon(Icons.mic, color: kGreen),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ReciteSetupPage(surah: s, fromAyah: 1, toAyah: min(total, max(1, ay))),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'اختبار تسميع',
                          icon: Icon(Icons.quiz_outlined, color: kGold),
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute(
                                builder: (_) => HifzQuizPage(surah: s, fromAyah: 1, toAyah: total),
                              ))
                              .then((_) => setState(() {})),
                        ),
                      ],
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

// ---------- اختبار التسميع التفاعلي (أكمل الآية + ما الآية التالية؟) ----------
class _QuizQuestion {
  const _QuizQuestion({
    required this.ayahNum,
    required this.prompt,
    required this.options,
    required this.correctIdx,
    required this.fullAyah,
  });
  final int ayahNum;
  final String prompt;
  final List<String> options;
  final int correctIdx;
  final String fullAyah;
}

class HifzQuizPage extends StatefulWidget {
  const HifzQuizPage({super.key, required this.surah, required this.fromAyah, required this.toAyah});
  final int surah;
  final int fromAyah;
  final int toAyah;

  @override
  State<HifzQuizPage> createState() => _HifzQuizPageState();
}

class _HifzQuizPageState extends State<HifzQuizPage> {
  final _rng = Random();
  int _mode = 0; // 0: أكمل الكلمة المفقودة، 1: ما الآية التالية؟
  late List<_QuizQuestion> _questions;
  int _index = 0;
  int _score = 0;
  int? _picked;
  final List<int> _mistakes = [];

  @override
  void initState() {
    super.initState();
    _buildQuiz();
  }

  void _buildQuiz() {
    final total = quran.getVerseCount(widget.surah);
    final start = widget.fromAyah.clamp(1, total);
    final end = widget.toAyah.clamp(start, total);
    final pool = [for (var a = start; a <= end; a++) a]..shuffle(_rng);
    final selected = pool.take(min(10, pool.length)).toList();

    // تجميع كلمات من السورة للمشتّتات
    final allWords = <String>{};
    for (var a = 1; a <= total; a++) {
      for (final w in cleanVerse(widget.surah, a).split(RegExp(r'\s+'))) {
        if (w.length >= 3) allWords.add(w);
      }
    }
    final wordBank = allWords.toList();
    final qs = <_QuizQuestion>[];

    for (final a in selected) {
      final text = cleanVerse(widget.surah, a);
      if (_mode == 1 && a < total && total >= 4) {
        final nextText = cleanVerse(widget.surah, a + 1);
        final others = <String>[];
        final cand = [for (var x = 1; x <= total; x++) if (x != a && x != a + 1) x]..shuffle(_rng);
        for (final x in cand.take(3)) {
          others.add(cleanVerse(widget.surah, x));
        }
        final opts = [nextText, ...others]..shuffle(_rng);
        qs.add(_QuizQuestion(
          ayahNum: a,
          prompt: 'ما الآية التي تلي:\n«$text» ﴿${arabicNumber(a)}﴾',
          options: opts,
          correctIdx: opts.indexOf(nextText),
          fullAyah: nextText,
        ));
      } else {
        final words = text.split(RegExp(r'\s+'));
        if (words.length < 2) continue;
        final hideIdx = words.length > 2 ? 1 + _rng.nextInt(words.length - 1) : 1;
        final answer = words[hideIdx];
        final masked = [...words]..[hideIdx] = ' _______ ';
        final distractors = wordBank.where((w) => w != answer).toList()..shuffle(_rng);
        final opts = [answer, ...distractors.take(3)]..shuffle(_rng);
        qs.add(_QuizQuestion(
          ayahNum: a,
          prompt: masked.join(' '),
          options: opts,
          correctIdx: opts.indexOf(answer),
          fullAyah: text,
        ));
      }
    }

    _questions = qs;
    _index = 0;
    _score = 0;
    _picked = null;
    _mistakes.clear();
  }

  void _choose(int i) {
    if (_picked != null) return;
    final q = _questions[_index];
    haptic();
    setState(() {
      _picked = i;
      if (i == q.correctIdx) {
        _score++;
      } else {
        _mistakes.add(q.ayahNum);
      }
    });
  }

  void _next() {
    setState(() {
      _index++;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final surahName = quran.getSurahNameArabic(widget.surah);
    final finished = _index >= _questions.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('اختبار حفظ سورة $surahName'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'نوع الاختبار',
            onSelected: (m) => setState(() {
              _mode = m;
              _buildQuiz();
            }),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('أكمل الكلمة المفقودة')),
              PopupMenuItem(value: 1, child: Text('ما الآية التالية؟')),
            ],
          ),
        ],
      ),
      body: Centered(
        child: _questions.isEmpty
            ? const Center(child: Text('النطاق المختار قصير جدًا للاختبار.'))
            : finished
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _score >= (_questions.length * 0.8) ? Icons.emoji_events : Icons.psychology,
                          size: 72,
                          color: kGold,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'نتيجتك: ${arabicNumber(_score)} من ${arabicNumber(_questions.length)}',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _score == _questions.length
                              ? 'ممتاز! حفظ متقن بحمد الله 🌟'
                              : _mistakes.isNotEmpty
                                  ? 'الآيات التي تحتاج مراجعة: ${_mistakes.map(arabicNumber).join('، ')}'
                                  : 'أداء رائع! استمر في المراجعة.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () async {
                            await HifzStore.markReviewed(
                              widget.surah,
                              passed: _score >= (_questions.length * 0.7),
                              testedAyahs: widget.toAyah,
                            );
                            if (context.mounted) {
                              toast(context, 'تم تسجيل نتيجة المراجعة في مركز الحفظ');
                              Navigator.pop(context);
                            }
                          },
                          icon: const Icon(Icons.check_circle),
                          label: const Text('حفظ النتيجة وتحديث جدول المراجعة'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => setState(_buildQuiz),
                          icon: const Icon(Icons.refresh),
                          label: const Text('إعادة الاختبار بأسئلة جديدة'),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: (_index + 1) / _questions.length,
                          color: kGold,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'سؤال ${arabicNumber(_index + 1)} من ${arabicNumber(_questions.length)} • الآية ${arabicNumber(_questions[_index].ayahNum)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 14),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: Card(
                            color: kDeep,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                _questions[_index].prompt,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: kQuranFont,
                                  fontSize: 24,
                                  height: 2.0,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: ListView(
                            children: [
                              for (var i = 0; i < _questions[_index].options.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Builder(builder: (_) {
                                    final q = _questions[_index];
                                    Color? bg;
                                    if (_picked != null) {
                                      if (i == q.correctIdx) {
                                        bg = kGreen.withValues(alpha: .28);
                                      } else if (i == _picked) {
                                        bg = Colors.red.withValues(alpha: .25);
                                      }
                                    }
                                    return Card(
                                      color: bg,
                                      child: ListTile(
                                        title: Text(
                                          q.options[i],
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: kQuranFont,
                                            fontSize: 21,
                                            height: 1.7,
                                          ),
                                        ),
                                        onTap: () => _choose(i),
                                      ),
                                    );
                                  }),
                                ),
                            ],
                          ),
                        ),
                        if (_picked != null)
                          FilledButton.icon(
                            onPressed: _next,
                            icon: const Icon(Icons.arrow_back),
                            label: Text(_index + 1 == _questions.length ? 'عرض النتيجة' : 'السؤال التالي'),
                          ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
