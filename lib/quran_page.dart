import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;

import 'audio.dart';
import 'main.dart';
import 'reader.dart';
import 'tafsir.dart';

const kQuranFont = 'AmiriQuran';

String arabicNumber(int n) {
  final str = n.toString();
  final buf = StringBuffer();
  for (final ch in str.split('')) {
    final d = int.tryParse(ch);
    buf.write(d != null ? '٠١٢٣٤٥٦٧٨٩'[d] : ch);
  }
  return buf.toString();
}

int? parseArInt(String raw) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final buf = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final i = ar.indexOf(ch);
    if (i != -1) {
      buf.write(i);
    } else {
      final j = fa.indexOf(ch);
      buf.write(j != -1 ? j : ch);
    }
  }
  return int.tryParse(buf.toString());
}

String normalizeAr(String s) => s
    .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

/// يُعيد نص الآية نظيفًا بدون تكرار البسملة في بداية الآية الأولى من السور
/// (باستثناء سورة الفاتحة حيث البسملة هي الآية الأولى، وسورة التوبة التي لا بسملة فيها).
String cleanVerse(int surah, int ayah) {
  final raw = quran.getVerse(surah, ayah).trim();
  if (ayah != 1 || surah == 1 || surah == 9) return raw;
  final parts = raw.split(RegExp(r'\s+'));
  if (parts.length > 4 && normalizeAr(parts.take(4).join(' ')) == 'بسم الله الرحمن الرحيم') {
    return parts.skip(4).join(' ').trim();
  }
  return raw;
}

// بداية كل جزء: (سورة، آية)
const _juzStart = <(int, int)>[
  (1, 1), (2, 142), (2, 253), (3, 93), (4, 24), (4, 148), (5, 82), (6, 111), (7, 88), (8, 41),
  (9, 93), (11, 6), (12, 53), (15, 2), (17, 1), (18, 75), (21, 1), (23, 1), (25, 21), (27, 56),
  (29, 46), (33, 31), (36, 28), (39, 32), (41, 47), (46, 1), (51, 31), (58, 1), (67, 1), (78, 1),
];

// مواضع سجدات التلاوة الخمس عشرة في القرآن الكريم
const kSajdahVerses = <(int, int)>[
  (7, 206), (13, 15), (16, 50), (17, 109), (19, 58),
  (22, 18), (22, 77), (25, 60), (27, 26), (32, 15),
  (38, 24), (41, 38), (53, 62), (84, 21), (96, 19),
];

int juzOf(int s, int a) {
  var j = 1;
  for (var i = 0; i < 30; i++) {
    final (js, ja) = _juzStart[i];
    if (js < s || (js == s && ja <= a)) j = i + 1;
  }
  return j;
}

// ---------- المرجعيات ----------
List<String> get bookmarks => prefs.getStringList('bm') ?? [];
bool isBookmarked(int s, int a) => bookmarks.contains('$s:$a');

Future<void> toggleBookmark(int s, int a) async {
  final l = [...bookmarks];
  final k = '$s:$a';
  l.contains(k) ? l.remove(k) : l.add(k);
  await prefs.setStringList('bm', l);
}

// ---------- الخواطر والملاحظات على الآيات ----------
List<String> get noteKeys => prefs.getStringList('noteKeys') ?? [];
String? getAyahNote(int s, int a) => prefs.getString('note_$s:$a');
bool hasAyahNote(int s, int a) => (getAyahNote(s, a) ?? '').trim().isNotEmpty;

Future<void> saveAyahNote(int s, int a, String text) async {
  final key = '$s:$a';
  final keys = [...noteKeys];
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    await prefs.remove('note_$key');
    keys.remove(key);
  } else {
    await prefs.setString('note_$key', trimmed);
    if (!keys.contains(key)) keys.insert(0, key);
  }
  await prefs.setStringList('noteKeys', keys);
}

// ---------- تظليل الآيات بالألوان ----------
const kHighlightColors = <Color>[
  Color(0x55E8C66A), // ذهبي
  Color(0x4D2E9E75), // أخضر
  Color(0x4D3B82F6), // أزرق
  Color(0x4DEC4899), // وردي
];

int? getAyahHighlight(int s, int a) => prefs.getInt('hl_$s:$a');

Future<void> setAyahHighlight(int s, int a, int? colorIndex) async {
  if (colorIndex == null) {
    await prefs.remove('hl_$s:$a');
  } else {
    await prefs.setInt('hl_$s:$a', colorIndex);
  }
}

String ayahShareText(int s, int a) =>
    '${cleanVerse(s, a)} ﴿${arabicNumber(a)}﴾\n[سورة ${quran.getSurahNameArabic(s)} - الآية ${arabicNumber(a)}]';

void toast(BuildContext c, String msg) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg)));

Future<void> openNoteEditor(BuildContext context, int s, int a, VoidCallback onChanged) async {
  final controller = TextEditingController(text: getAyahNote(s, a) ?? '');
  final saved = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text('خاطرة على سورة ${quran.getSurahNameArabic(s)} (${arabicNumber(a)})'),
      content: TextField(
        controller: controller,
        maxLines: 5,
        minLines: 3,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'اكتب تدبرك أو ملاحظتك على هذه الآية...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        if (hasAyahNote(s, a))
          TextButton(
            onPressed: () {
              controller.clear();
              Navigator.pop(d, true);
            },
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ')),
      ],
    ),
  );
  if (saved == true) {
    await saveAyahNote(s, a, controller.text);
    onChanged();
    if (context.mounted) {
      toast(context, controller.text.trim().isEmpty ? 'تم حذف الخاطرة' : 'تم حفظ الخاطرة');
    }
  }
  controller.dispose();
}

Future<void> showAyahActions(BuildContext context, int s, int a, VoidCallback onChanged) {
  final page = quran.getPageNumber(s, a);
  final juz = juzOf(s, a);
  final isSajdah = quran.isSajdahVerse(s, a);
  final note = getAyahNote(s, a);
  var showEn = false;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheetCtx, setSheet) {
        final hl = getAyahHighlight(s, a);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'سورة ${quran.getSurahNameArabic(s)} - الآية ${arabicNumber(a)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    Chip(label: Text('الجزء ${arabicNumber(juz)}'), visualDensity: VisualDensity.compact),
                    Chip(label: Text('صفحة ${arabicNumber(page)}'), visualDensity: VisualDensity.compact),
                    if (isSajdah)
                      const Chip(
                        avatar: Icon(Icons.mosque, size: 16),
                        label: Text('آية سجدة ۩'),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (note != null && note.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: kGold.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kGold.withValues(alpha: .6)),
                    ),
                    child: Text('📝 $note', style: const TextStyle(fontSize: 14, height: 1.6)),
                  ),
                if (showEn)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(sheetCtx).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      quran.getVerseTranslation(s, a),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('تظليل: ', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    for (var i = 0; i < kHighlightColors.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () async {
                            await setAyahHighlight(s, a, hl == i ? null : i);
                            setSheet(() {});
                            onChanged();
                          },
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: kHighlightColors[i].withValues(alpha: .85),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: hl == i ? Theme.of(sheetCtx).colorScheme.onSurface : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: hl == i ? const Icon(Icons.check, size: 16) : null,
                          ),
                        ),
                      ),
                    if (hl != null)
                      IconButton(
                        tooltip: 'إزالة التظليل',
                        icon: const Icon(Icons.format_color_reset, size: 20),
                        onPressed: () async {
                          await setAyahHighlight(s, a, null);
                          setSheet(() {});
                          onChanged();
                        },
                      ),
                  ],
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: const Text('استماع من هذه الآية'),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await QuranAudio.I.play(s, from: a);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('التفسير'),
                  onTap: () {
                    Navigator.pop(sheet);
                    showTafsir(context, s, a);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: Text(showEn ? 'إخفاء الترجمة الإنجليزية' : 'عرض الترجمة الإنجليزية'),
                  onTap: () => setSheet(() => showEn = !showEn),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: Text(hasAyahNote(s, a) ? 'تعديل الخاطرة / التدبر' : 'إضافة خاطرة / تدبر'),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await openNoteEditor(context, s, a, onChanged);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.copy),
                  title: const Text('نسخ الآية'),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await Clipboard.setData(ClipboardData(text: ayahShareText(s, a)));
                    if (context.mounted) toast(context, 'تم نسخ الآية');
                  },
                ),
                ListTile(
                  leading: Icon(isBookmarked(s, a) ? Icons.bookmark_remove : Icons.bookmark_add),
                  title: Text(isBookmarked(s, a) ? 'إزالة من المرجعيات' : 'إضافة إلى المرجعيات'),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await toggleBookmark(s, a);
                    onChanged();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.flag),
                  title: const Text('جعلها موضع القراءة الحالي'),
                  onTap: () async {
                    Navigator.pop(sheet);
                    await prefs.setInt('lastSurah', s);
                    await prefs.setInt('lastAyah', a);
                    onChanged();
                    if (context.mounted) toast(context, 'تم حفظ موضع القراءة');
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> openSurah(BuildContext context, int surah, [int ayah = 1]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => SurahPage(surah: surah, startAyah: ayah)));

Future<void> openMushafPage(BuildContext context, int page) async {
  final clamped = page.clamp(1, quran.totalPagesCount);
  final data = quran.getPageData(clamped);
  if (data.isNotEmpty && data.first is Map) {
    final first = data.first as Map;
    final surah = (first['surah'] as num?)?.toInt() ?? 1;
    final start = (first['start'] as num?)?.toInt() ?? 1;
    await openSurah(context, surah, start);
  }
}

// ---------- الصفحة الرئيسية للقرآن ----------
class QuranPage extends StatefulWidget {
  const QuranPage({super.key});

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  String _query = '';
  int _revFilter = 0; // 0: الكل، 1: مكية، 2: مدنية

  Future<void> _open(int s, [int a = 1]) async {
    await openSurah(context, s, a);
    if (mounted) setState(() {});
  }

  Future<void> _askPage() async {
    final c = TextEditingController();
    final p = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('انتقال إلى صفحة (١ - ٦٠٤)'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'رقم الصفحة في المصحف'),
          onSubmitted: (v) => Navigator.pop(d, parseArInt(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, parseArInt(c.text)), child: const Text('فتح')),
        ],
      ),
    );
    c.dispose();
    if (p != null && p >= 1 && p <= quran.totalPagesCount && mounted) {
      await openMushafPage(context, p);
      if (mounted) setState(() {});
    }
  }

  Widget _surahs() {
    final q = normalizeAr(_query.trim());
    final list = [
      for (var i = 1; i <= quran.totalSurahCount; i++)
        if ((normalizeAr(quran.getSurahNameArabic(i)).contains(q) || '$i' == q || arabicNumber(i) == q) &&
            (_revFilter == 0 ||
                (_revFilter == 1 && quran.getPlaceOfRevelation(i).toLowerCase().startsWith('mak')) ||
                (_revFilter == 2 && !quran.getPlaceOfRevelation(i).toLowerCase().startsWith('mak'))))
          i,
    ];
    final lastSurah = prefs.getInt('lastSurah');
    final lastAyah = prefs.getInt('lastAyah') ?? 1;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              for (final (idx, label) in [(0, 'الكل (١١٤)'), (1, 'مكية (٨٦)'), (2, 'مدنية (٢٨)')])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: FilterChip(
                    label: Text(label),
                    selected: _revFilter == idx,
                    onSelected: (_) => setState(() => _revFilter = idx),
                  ),
                ),
            ],
          ),
        ),
        if (lastSurah != null && q.isEmpty && _revFilter == 0)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            color: scheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.bookmark),
              title: const Text('متابعة القراءة'),
              subtitle: Text('سورة ${quran.getSurahNameArabic(lastSurah)} - الآية ${arabicNumber(lastAyah)}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _open(lastSurah, lastAyah),
            ),
          ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('لا توجد نتائج'))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final makki = quran.getPlaceOfRevelation(s).toLowerCase().startsWith('mak');
                    final startPage = quran.getPageNumber(s, 1);
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: scheme.secondaryContainer,
                        child: Text(arabicNumber(s), style: const TextStyle(fontSize: 14)),
                      ),
                      title: Text('سورة ${quran.getSurahNameArabic(s)}',
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${makki ? 'مكية' : 'مدنية'} • آياتها ${arabicNumber(quran.getVerseCount(s))} • ص ${arabicNumber(startPage)}'),
                      trailing: Text('ج ${arabicNumber(juzOf(s, 1))}',
                          style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600)),
                      onTap: () => _open(s),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _juz() => ListView.builder(
        itemCount: 30,
        itemBuilder: (_, i) {
          final (s, a) = _juzStart[i];
          final page = quran.getPageNumber(s, a);
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Text(arabicNumber(i + 1), style: const TextStyle(fontSize: 14)),
            ),
            title: Text('الجزء ${arabicNumber(i + 1)}', style: const TextStyle(fontSize: 19)),
            subtitle: Text('يبدأ من سورة ${quran.getSurahNameArabic(s)} - الآية ${arabicNumber(a)} (ص ${arabicNumber(page)})'),
            onTap: () => _open(s, a),
          );
        },
      );

  Widget _sajdahAndPages() {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: scheme.primaryContainer,
          child: ListTile(
            leading: const Icon(Icons.auto_stories),
            title: const Text('انتقال سريع إلى صفحة في المصحف'),
            subtitle: const Text('المصحف الشريف • ٦٠٤ صفحة'),
            trailing: FilledButton(onPressed: _askPage, child: const Text('اختر صفحة')),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Text('مواضع سجدات التلاوة (١٥ سجدة)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ),
        for (var i = 0; i < kSajdahVerses.length; i++)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: kGold.withValues(alpha: .25),
                child: Text(arabicNumber(i + 1), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              title: Text(
                'سورة ${quran.getSurahNameArabic(kSajdahVerses[i].$1)} • الآية ${arabicNumber(kSajdahVerses[i].$2)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                cleanVerse(kSajdahVerses[i].$1, kSajdahVerses[i].$2),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: kQuranFont, fontSize: 18),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _open(kSajdahVerses[i].$1, kSajdahVerses[i].$2),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('القرآن الكريم'),
            actions: [
              IconButton(
                tooltip: 'انتقال إلى صفحة',
                icon: const Icon(Icons.find_in_page_outlined),
                onPressed: _askPage,
              ),
              IconButton(
                tooltip: 'بحث في الآيات',
                icon: const Icon(Icons.manage_search),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VerseSearchPage()));
                  if (mounted) setState(() {});
                },
              ),
              IconButton(
                tooltip: 'المرجعيات والخواطر',
                icon: const Icon(Icons.bookmarks),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BookmarksPage()));
                  if (mounted) setState(() {});
                },
              ),
            ],
            bottom: const TabBar(
              labelPadding: EdgeInsets.symmetric(horizontal: 6),
              tabs: [
                Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('السور'))),
                Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الأجزاء'))),
                Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text('الصفحات والسجدات'))),
              ],
            ),
          ),
          body: Centered(child: TabBarView(children: [_surahs(), _juz(), _sajdahAndPages()])),
        ),
      );
}

// ---------- البحث في الآيات ----------
List<(int, int, String)>? _verseIndex;

class VerseSearchPage extends StatefulWidget {
  const VerseSearchPage({super.key});

  @override
  State<VerseSearchPage> createState() => _VerseSearchPageState();
}

class _VerseSearchPageState extends State<VerseSearchPage> {
  List<(int, int)> _results = [];
  String _q = '';
  bool _ready = _verseIndex != null;

  @override
  void initState() {
    super.initState();
    if (!_ready) _build();
  }

  Future<void> _build() async {
    final l = <(int, int, String)>[];
    for (var s = 1; s <= quran.totalSurahCount; s++) {
      for (var a = 1; a <= quran.getVerseCount(s); a++) {
        l.add((s, a, normalizeAr(cleanVerse(s, a))));
      }
      if (s % 6 == 0) await Future<void>.delayed(Duration.zero);
    }
    _verseIndex = l;
    if (mounted) setState(() => _ready = true);
  }

  void _search(String text) {
    final words = normalizeAr(text.trim()).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final found = <(int, int)>[];
    if (words.isNotEmpty && normalizeAr(text.trim()).length >= 2) {
      for (final (s, a, t) in _verseIndex!) {
        if (words.every(t.contains)) found.add((s, a));
      }
    }
    setState(() {
      _q = text.trim();
      _results = found;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('بحث في الآيات')),
        body: Centered(
          child: !_ready
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        autofocus: true,
                        onChanged: _search,
                        decoration: InputDecoration(
                          hintText: 'اكتب كلمة أو أكثر من الآية',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                      ),
                    ),
                    if (_q.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(_results.length > 100
                            ? 'عدد النتائج ${arabicNumber(_results.length)} (يُعرض أول ١٠٠)'
                            : 'عدد النتائج ${arabicNumber(_results.length)}'),
                      ),
                    Expanded(
                      child: ListView.separated(
                        itemCount: _results.length > 100 ? 100 : _results.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final (s, a) = _results[i];
                          return ListTile(
                            title: Text(cleanVerse(s, a),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: kQuranFont, fontSize: 21, height: 1.9)),
                            subtitle: Text('سورة ${quran.getSurahNameArabic(s)} • الآية ${arabicNumber(a)}'),
                            onTap: () => openSurah(context, s, a),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      );
}

// ---------- المرجعيات والخواطر ----------
class BookmarksPage extends StatefulWidget {
  const BookmarksPage({super.key});

  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  Widget _bookmarksTab() {
    final items = bookmarks.map((e) {
      final p = e.split(':');
      return (int.parse(p[0]), int.parse(p[1]));
    }).toList();
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا توجد مرجعيات بعد.\nاضغط على أي آية أثناء القراءة لإضافتها.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
        ),
      );
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final (s, a) = items[i];
        return ListTile(
          title: Text(cleanVerse(s, a),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: kQuranFont, fontSize: 21, height: 1.9)),
          subtitle: Text('سورة ${quran.getSurahNameArabic(s)} • الآية ${arabicNumber(a)}'),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await toggleBookmark(s, a);
              if (mounted) setState(() {});
            },
          ),
          onTap: () async {
            await openSurah(context, s, a);
            if (mounted) setState(() {});
          },
        );
      },
    );
  }

  Widget _notesTab() {
    final items = noteKeys.map((e) {
      final p = e.split(':');
      return (int.parse(p[0]), int.parse(p[1]));
    }).where((pair) => hasAyahNote(pair.$1, pair.$2)).toList();

    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا توجد خواطر أو ملاحظات بعد.\nاضغط على أي آية أثناء القراءة لكتابة تدبرك عليها.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final (s, a) = items[i];
        final note = getAyahNote(s, a) ?? '';
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await openSurah(context, s, a);
              if (mounted) setState(() {});
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'سورة ${quran.getSurahNameArabic(s)} • الآية ${arabicNumber(a)}',
                          style: const TextStyle(color: kGold, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        tooltip: 'تعديل',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => openNoteEditor(context, s, a, () {
                          if (mounted) setState(() {});
                        }),
                      ),
                    ],
                  ),
                  Text(
                    cleanVerse(s, a),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: kQuranFont, fontSize: 19, height: 1.8),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kGold.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(note, style: const TextStyle(fontSize: 15, height: 1.6)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('المرجعيات والخواطر'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'المرجعيات'),
                Tab(text: 'خواطري وتدبري'),
              ],
            ),
          ),
          body: Centered(child: TabBarView(children: [_bookmarksTab(), _notesTab()])),
        ),
      );
}