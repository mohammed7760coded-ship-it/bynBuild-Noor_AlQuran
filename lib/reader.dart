import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'audio.dart';
import 'hifz.dart';
import 'main.dart';
import 'quran_page.dart';
import 'surah_stories.dart';

const _chunk = 6; // عدد الآيات في كل كتلة نص متصلة

class _ReadTheme {
  const _ReadTheme(this.name, this.outer, this.paper, this.text);
  final String name;
  final Color outer, paper, text;
}

const _themes = <_ReadTheme>[
  _ReadTheme('ورقي', Color(0xFFE6DBBC), Color(0xFFFBF4DF), Color(0xFF1A1A1A)),
  _ReadTheme('نعناعي', Color(0xFFC9DEDB), Color(0xFFE0F2F1), Color(0xFF101010)),
  _ReadTheme('أبيض', Color(0xFFE4E4E4), Color(0xFFFFFFFF), Color(0xFF101010)),
  _ReadTheme('ليلي', Color(0xFF0A0F0E), Color(0xFF15201D), Color(0xFFEDE3C2)),
  _ReadTheme('أسود', Color(0xFF000000), Color(0xFF000000), Color(0xFFE9DFBF)),
];

class SurahPage extends StatefulWidget {
  const SurahPage({super.key, required this.surah, this.startAyah = 1, this.initialHifz = false});
  final int surah;
  final int startAyah;
  final bool initialHifz;

  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  final _scroll = ItemScrollController();
  final _scrollOffset = ScrollOffsetController();
  final _positions = ItemPositionsListener.create();
  final _recs = <int, TapGestureRecognizer>{};
  Timer? _timer;
  Timer? _autoTimer;
  bool _armed = false;
  int? _focus;
  int? _selected;

  // وضع ملء الشاشة (بدون تشتيت)
  bool _fullScreen = false;

  // وضع الحفظ والمراجعة المتقدم
  late bool _hifzMode = widget.initialHifz;
  int _hifzHideLevel = 0; // 0: إخفاء كلي، 1: إظهار أول كلمة فقط، 2: إخفاء نصف الكلمات
  final Set<int> _revealed = <int>{};
  int _hifzFrom = 1;
  late int _hifzTo = min(5, quran.getVerseCount(widget.surah));
  int _hifzRepeatAyah = 3;
  int _hifzRepeatRange = 2;
  int _hifzPauseSec = 0;

  // التمرير التلقائي السلس عبر شريط السحب الجانبي (0.0 = متوقف، حتى 1.0 = أسرع)
  double _autoSlider = 0.0;
  bool _draggingBar = false;
  int _currentChunk = 0;

  bool get _isAutoScrolling => _autoSlider > 0.04;

  double _font = (prefs.getDouble('fontSize') ?? 30).clamp(20.0, 48.0);
  double _line = prefs.getDouble('lineH') ?? 2.1;
  int _theme = (prefs.getInt('readTheme') ?? 0).clamp(0, _themes.length - 1);
  bool _wake = prefs.getBool('wake') ?? false;
  bool _showTranslation = prefs.getBool('showTr') ?? false;

  late final int _count = quran.getVerseCount(widget.surah);
  int get _chunks => (_count + _chunk - 1) ~/ _chunk;
  _ReadTheme get _t => _themes[_theme];

  @override
  void initState() {
    super.initState();
    _focus = widget.startAyah > 1 ? widget.startAyah : null;
    _hifzFrom = widget.startAyah.clamp(1, _count);
    _hifzTo = min(_hifzFrom + 4, _count);
    _positions.itemPositions.addListener(_onPositions);
    Future<void>.delayed(const Duration(milliseconds: 1500), () => _armed = true);
    if (_wake) _setWake(true);
    QuranAudio.I.current.addListener(_onAudio);
    QuranAudio.I.error.addListener(_onAudioError);
  }

  // ---- التلاوة الصوتية ----
  int? _playChunk;

  void _onAudio() {
    if (!mounted) return;
    final c = QuranAudio.I.current.value;
    if (c != null && c.$1 == widget.surah && c.$2 >= 1) {
      final chunkIdx = 1 + (c.$2 - 1) ~/ _chunk;
      final prev = _playChunk;
      _playChunk = chunkIdx;
      if (prev != chunkIdx && _scroll.isAttached) {
        _scroll.scrollTo(index: chunkIdx, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
      }
    } else {
      _playChunk = null;
    }
    setState(() {});
  }

  void _onAudioError() {
    final e = QuranAudio.I.error.value;
    if (e != null && mounted) toast(context, e);
  }

  int get _visibleAyah {
    final idx = _currentChunk;
    return idx <= 0 ? 1 : min((idx - 1) * _chunk + 1, _count);
  }

  Future<void> _toggleAudio() async {
    final au = QuranAudio.I;
    final c = au.current.value;
    if (c != null && c.$1 == widget.surah) {
      await au.toggle();
      return;
    }
    haptic();
    await au.play(widget.surah, from: _visibleAyah);
  }

  @override
  void dispose() {
    QuranAudio.I.current.removeListener(_onAudio);
    QuranAudio.I.error.removeListener(_onAudioError);
    _timer?.cancel();
    _autoTimer?.cancel();
    _positions.itemPositions.removeListener(_onPositions);
    for (final r in _recs.values) {
      r.dispose();
    }
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _setWake(false);
    super.dispose();
  }

  Future<void> _setWake(bool v) async {
    try {
      await WakelockPlus.toggle(enable: v);
    } catch (_) {}
  }

  void _onPositions() {
    final vis = _positions.itemPositions.value.where((p) => p.itemTrailingEdge > 0.05);
    if (vis.isNotEmpty) {
      _currentChunk = vis.map((p) => p.index).reduce(min);
    }
    if (!_armed) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 700), _save);
  }

  bool _isAtBottom() {
    final items = _positions.itemPositions.value;
    if (items.isEmpty) return false;
    for (final p in items) {
      if (p.index == _chunks + 1 && p.itemTrailingEdge <= 1.01) return true;
    }
    return false;
  }

  void _setAutoSlider(double frac) {
    final clamped = frac.clamp(0.0, 1.0);
    final effective = clamped <= 0.04 ? 0.0 : clamped;
    setState(() => _autoSlider = effective);
    if (effective == 0.0) {
      _autoTimer?.cancel();
      _autoTimer = null;
      return;
    }
    if (_autoTimer != null) return;
    _autoTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || !_isAutoScrolling) {
        _autoTimer?.cancel();
        _autoTimer = null;
        return;
      }
      if (_isAtBottom()) {
        _autoTimer?.cancel();
        _autoTimer = null;
        setState(() => _autoSlider = 0.0);
        return;
      }
      if (_scroll.isAttached) {
        final pxPerSec = 14.0 + _autoSlider * 146.0;
        unawaited(_scrollOffset.animateScroll(
          offset: pxPerSec * 0.25,
          duration: const Duration(milliseconds: 250),
          curve: Curves.linear,
        ));
      }
    });
  }

  void _handleSideBarDrag(double localY, double trackHeight) {
    if (trackHeight <= 0) return;
    _draggingBar = true;
    _setAutoSlider(localY / trackHeight);
  }

  String _autoSpeedLabel() {
    if (!_isAutoScrolling) return 'متوقف';
    if (_autoSlider <= 0.30) return 'بطيء';
    if (_autoSlider <= 0.65) return 'متوسط';
    return 'سريع';
  }

  void _toggleAutoScroll() {
    if (_isAutoScrolling) {
      _setAutoSlider(0.0);
    } else {
      _setAutoSlider(0.35);
    }
  }

  void _setFullScreen(bool v) {
    setState(() => _fullScreen = v);
    SystemChrome.setEnabledSystemUIMode(
      v ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  // حفظ موضع القراءة تلقائيًا
  void _save() {
    final vis = _positions.itemPositions.value.where((p) => p.itemTrailingEdge > 0.05);
    if (vis.isEmpty) return;
    final idx = vis.map((p) => p.index).reduce(min);
    final ayah = idx <= 0 ? 1 : min((idx - 1) * _chunk + 1, _count);
    prefs.setInt('lastSurah', widget.surah);
    prefs.setInt('lastAyah', ayah);
  }

  TapGestureRecognizer _rec(int n) =>
      _recs.putIfAbsent(n, () => TapGestureRecognizer()..onTap = () => _tapAyah(n));

  void _tapAyah(int n) {
    if (_hifzMode) {
      haptic();
      setState(() {
        if (_revealed.contains(n)) {
          _revealed.remove(n);
        } else {
          _revealed.add(n);
        }
      });
      return;
    }
    setState(() => _selected = n);
    showAyahActions(context, widget.surah, n, () {
      if (mounted) setState(() {});
    }).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  void _goSurah(int s) =>
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SurahPage(surah: s)));

  void _jumpToAyah(int a) {
    setState(() => _focus = a);
    _scroll.jumpTo(index: 1 + (a - 1) ~/ _chunk);
  }

  Future<void> _askAyah() async {
    final c = TextEditingController();
    final a = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('اذهب إلى آية (١ - ${arabicNumber(_count)})'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'رقم الآية'),
          onSubmitted: (v) => Navigator.pop(d, parseArInt(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, parseArInt(c.text)), child: const Text('اذهب')),
        ],
      ),
    );
    c.dispose();
    if (a != null && a >= 1 && a <= _count) _jumpToAyah(a);
  }

  // نافذة إعداد التكرار والربط الصوتي للحفظ
  void _openHifzRangeDialog() {
    var from = _hifzFrom.clamp(1, _count);
    var to = _hifzTo.clamp(from, _count);
    var repAyah = _hifzRepeatAyah;
    var repRange = _hifzRepeatRange;
    var pauseSec = _hifzPauseSec;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('التكرار والربط للحفظ المتقن',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text('نطاق الحفظ: من الآية ${arabicNumber(from)} إلى ${arabicNumber(to)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                RangeSlider(
                  values: RangeValues(from.toDouble(), to.toDouble()),
                  min: 1,
                  max: _count.toDouble(),
                  divisions: _count > 1 ? _count - 1 : 1,
                  onChanged: (v) => setSheet(() {
                    from = v.start.round();
                    to = v.end.round();
                  }),
                ),
                Text('تكرار كل آية بمفردها: ${arabicNumber(repAyah)} مرات',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Slider(
                  value: repAyah.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (v) => setSheet(() => repAyah = v.round()),
                ),
                Text('تكرار المقطع كاملًا للربط: ${arabicNumber(repRange)} مرات',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Slider(
                  value: repRange.toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  onChanged: (v) => setSheet(() => repRange = v.round()),
                ),
                Text('فترة صمت بعد كل آية للترديد: ${pauseSec == 0 ? 'بدون' : '${arabicNumber(pauseSec)} ثوانٍ'}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Slider(
                  value: pauseSec.toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  onChanged: (v) => setSheet(() => pauseSec = v.round()),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _hifzFrom = from;
                      _hifzTo = to;
                      _hifzRepeatAyah = repAyah;
                      _hifzRepeatRange = repRange;
                      _hifzPauseSec = pauseSec;
                    });
                    Navigator.pop(sheet);
                    _jumpToAyah(from);
                    QuranAudio.I.playHifzRange(
                      widget.surah,
                      from: from,
                      to: to,
                      repeatAyah: repAyah,
                      repeatRange: repRange,
                      pauseSeconds: pauseSec,
                    );
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('بدء التلاوة المكررة للحفظ'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, setSheet) {
          void both(VoidCallback f) {
            setState(f);
            setSheet(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.headphones),
                    title: const Text('التلاوة الصوتية: القارئ والتكرار والتحميل'),
                    subtitle: Text(currentReciterDisplayName),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      Navigator.pop(sheet);
                      await showAudioOptions(context, widget.surah);
                    },
                  ),
                  const Divider(),
                  const Text('خلفية القراءة', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < _themes.length; i++)
                        ChoiceChip(
                          avatar: CircleAvatar(backgroundColor: _themes[i].paper, radius: 9),
                          label: Text(_themes[i].name),
                          selected: _theme == i,
                          onSelected: (_) => both(() {
                            _theme = i;
                            prefs.setInt('readTheme', i);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('حجم الخط: ${arabicNumber(_font.round())}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Slider(
                    value: _font,
                    min: 20,
                    max: 48,
                    divisions: 14,
                    onChanged: (v) => both(() => _font = v),
                    onChangeEnd: (v) => prefs.setDouble('fontSize', v),
                  ),
                  const Text('تباعد الأسطر', style: TextStyle(fontWeight: FontWeight.bold)),
                  Slider(
                    value: _line,
                    min: 1.6,
                    max: 2.8,
                    onChanged: (v) => both(() => _line = v),
                    onChangeEnd: (v) => prefs.setDouble('lineH', v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('عرض الترجمة الإنجليزية أسفل الآيات'),
                    value: _showTranslation,
                    onChanged: (v) {
                      both(() => _showTranslation = v);
                      prefs.setBool('showTr', v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إبقاء الشاشة مضاءة أثناء القراءة'),
                    value: _wake,
                    onChanged: (v) {
                      both(() => _wake = v);
                      prefs.setBool('wake', v);
                      _setWake(v);
                    },
                  ),
                  const Divider(),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('سرعة التمرير التلقائي', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('إيقاف')),
                          ButtonSegment(value: 1, label: Text('بطيء')),
                          ButtonSegment(value: 2, label: Text('متوسط')),
                          ButtonSegment(value: 3, label: Text('سريع')),
                        ],
                        selected: {
                          !_isAutoScrolling
                              ? 0
                              : (_autoSlider <= 0.30 ? 1 : (_autoSlider <= 0.65 ? 2 : 3))
                        },
                        onSelectionChanged: (v) {
                          const presets = [0.0, 0.22, 0.48, 0.80];
                          _setAutoSlider(presets[v.first]);
                          setSheet(() {});
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _paper(Widget child, {EdgeInsets padding = EdgeInsets.zero}) => Container(
        margin: const EdgeInsets.only(right: 26, left: 8),
        padding: padding,
        color: _t.paper,
        child: child,
      );

  Widget _banner() {
    final s = widget.surah;
    final makki = quran.getPlaceOfRevelation(s).toLowerCase().startsWith('mak');
    final startPage = quran.getPageNumber(s, 1);
    return _paper(
      Column(
        children: [
          Container(
            height: 94,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [kGreen, kDeep]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kGold, width: 2),
            ),
            child: Container(
              margin: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: kGold.withValues(alpha: .5)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 50, child: CustomPaint(painter: _OrnamentPainter())),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          child: Text('سورة ${quran.getSurahNameArabic(s)}',
                              style: TextStyle(
                                  fontFamily: kQuranFont, color: kGold, fontSize: 30, fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          child: Text(
                            '${makki ? 'مكية' : 'مدنية'} • آياتها ${arabicNumber(_count)} • الجزء ${arabicNumber(juzOf(s, 1))} • ص ${arabicNumber(startPage)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 50, child: CustomPaint(painter: _OrnamentPainter())),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // أزرار سريعة: قصة السورة + اختبار التسميع
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ActionChip(
                avatar: Icon(Icons.auto_stories, size: 16, color: kGreen),
                label: const Text('قصة السورة وسبب النزول', style: TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: () => openSurahStoryDetail(context, s),
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: Icon(Icons.quiz_outlined, size: 16, color: kGreen),
                label: const Text('اختبار حفظ', style: TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => HifzQuizPage(surah: s, fromAyah: 1, toAyah: _count)),
                ),
              ),
            ],
          ),
          if (s != 1 && s != 9)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  quran.basmala,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kQuranFont, fontSize: _font, height: _line, color: _t.text),
                ),
              ),
            ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
    );
  }

  Widget _marker(int n) {
    final bm = isBookmarked(widget.surah, n);
    final noted = hasAyahNote(widget.surah, n);
    final sajdah = quran.isSajdahVerse(widget.surah, n);
    final d = _font * .95;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sajdah)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text('۩', style: TextStyle(fontSize: _font * .85, color: kGold, fontWeight: FontWeight.bold)),
          ),
        Container(
          width: d,
          height: d,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bm ? kGold : (noted ? kGreen.withValues(alpha: .22) : null),
            border: Border.all(color: noted ? kGreen : kGold, width: 1.6),
          ),
          child: Text(
            arabicNumber(n),
            style: TextStyle(
              fontSize: d * (n > 99 ? .34 : .42),
              height: 1,
              fontWeight: FontWeight.bold,
              color: bm ? Colors.black : _t.text,
            ),
          ),
        ),
      ],
    );
  }

  Color? _bg(int n) {
    if (_hifzMode && !_revealed.contains(n)) {
      return _t.text.withValues(alpha: .10);
    }
    final pc = QuranAudio.I.current.value;
    if (pc != null && pc.$1 == widget.surah && pc.$2 == n) return kGold.withValues(alpha: .55);
    if (_selected == n) return kGold.withValues(alpha: .42);
    if (_focus == n) return kGold.withValues(alpha: .28);
    final hl = getAyahHighlight(widget.surah, n);
    if (hl != null && hl >= 0 && hl < kHighlightColors.length) {
      return kHighlightColors[hl];
    }
    if (prefs.getInt('lastSurah') == widget.surah && prefs.getInt('lastAyah') == n) {
      return kGreen.withValues(alpha: .20);
    }
    return null;
  }

  /// بناء عرض الآية وفق مستوى الإخفاء الذكي في وضع الحفظ
  List<InlineSpan> _buildVerseSpans(int s, int n) {
    final text = cleanVerse(s, n);
    final hidden = _hifzMode && !_revealed.contains(n);

    if (!hidden || _hifzHideLevel == 0) {
      return [
        TextSpan(
          text: text,
          recognizer: _rec(n),
          style: TextStyle(
            backgroundColor: _bg(n),
            color: hidden ? Colors.transparent : _t.text,
          ),
        ),
      ];
    }

    final words = text.split(RegExp(r'\s+'));
    if (_hifzHideLevel == 1) {
      // إظهار أول كلمة فقط لتنشيط الذاكرة
      final first = words.isNotEmpty ? words.first : '';
      final rest = words.length > 1 ? ' ${words.skip(1).join(' ')}' : '';
      return [
        TextSpan(
          text: first,
          recognizer: _rec(n),
          style: TextStyle(
            color: _theme >= 3 ? kGold : kGreen,
            fontWeight: FontWeight.bold,
            backgroundColor: _bg(n),
          ),
        ),
        TextSpan(
          text: rest,
          recognizer: _rec(n),
          style: TextStyle(color: Colors.transparent, backgroundColor: _bg(n)),
        ),
      ];
    }

    // إخفاء نصف الكلمات بالتناوب (اختبار تثبيت)
    return [
      for (var i = 0; i < words.length; i++)
        TextSpan(
          text: '${words[i]}${i + 1 < words.length ? ' ' : ''}',
          recognizer: _rec(n),
          style: TextStyle(
            color: i.isOdd ? Colors.transparent : _t.text,
            backgroundColor: i.isOdd ? _t.text.withValues(alpha: .16) : null,
          ),
        ),
    ];
  }

  Widget _chunkItem(int ci) {
    final s = widget.surah;
    final from = ci * _chunk + 1;
    final to = min(from + _chunk - 1, _count);
    final firstPage = quran.getPageNumber(s, from);
    final prevPage = from > 1 ? quran.getPageNumber(s, from - 1) : firstPage;
    final showPageHeader = ci == 0 || firstPage != prevPage;

    if (_showTranslation && !_hifzMode) {
      return _paper(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPageHeader) _pageDivider(firstPage, juzOf(s, from)),
            for (var n = from; n <= to; n++)
              InkWell(
                onTap: () => _tapAyah(n),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                    color: _bg(n),
                    border: Border(bottom: BorderSide(color: kGold.withValues(alpha: .25))),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: cleanVerse(s, n)),
                          WidgetSpan(alignment: PlaceholderAlignment.middle, child: _marker(n)),
                        ]),
                        textAlign: TextAlign.right,
                        style: TextStyle(fontFamily: kQuranFont, fontSize: _font, height: _line, color: _t.text),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        quran.getVerseTranslation(s, n),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 14, height: 1.5, color: _t.text.withValues(alpha: .78)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      );
    }

    List<InlineSpan> markerSpans(int n) {
      final bm = isBookmarked(s, n);
      final noted = hasAyahNote(s, n);
      final sajdah = quran.isSajdahVerse(s, n);
      return [
        if (sajdah)
          TextSpan(
            text: ' ۩',
            recognizer: _rec(n),
            style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: _font * .88),
          ),
        TextSpan(
          text: ' ﴿${arabicNumber(n)}﴾ ',
          recognizer: _rec(n),
          style: TextStyle(
            fontFamily: kQuranFont,
            color: noted && !bm ? (_theme >= 3 ? kGold : kGreen) : kGold,
            fontWeight: bm || noted ? FontWeight.bold : FontWeight.normal,
            backgroundColor: bm ? kGold.withValues(alpha: .22) : null,
            fontSize: _font * .84,
          ),
        ),
      ];
    }

    final fatihahBasmala = s == 1 && ci == 0;
    final bodyFrom = fatihahBasmala ? from + 1 : from;
    final spans = <InlineSpan>[
      for (var n = bodyFrom; n <= to; n++) ...[
        ..._buildVerseSpans(s, n),
        ...markerSpans(n),
      ],
    ];
    return _paper(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showPageHeader && ci > 0) _pageDivider(firstPage, juzOf(s, from)),
          if (fatihahBasmala)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text.rich(
                TextSpan(children: [
                  ..._buildVerseSpans(s, 1),
                  ...markerSpans(1),
                ]),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kQuranFont, fontSize: _font, height: _line, color: _t.text),
              ),
            ),
          if (spans.isNotEmpty)
            Text.rich(
              TextSpan(children: spans),
              textAlign: TextAlign.justify,
              style: TextStyle(fontFamily: kQuranFont, fontSize: _font, height: _line, color: _t.text),
            ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    );
  }

  Widget _pageDivider(int page, int juz) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(child: Divider(color: kGold.withValues(alpha: .5))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: kGold.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kGold.withValues(alpha: .5)),
              ),
              child: Text(
                'صفحة ${arabicNumber(page)} • الجزء ${arabicNumber(juz)}',
                style: TextStyle(fontSize: 11, color: _t.text.withValues(alpha: .8), fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(child: Divider(color: kGold.withValues(alpha: .5))),
          ],
        ),
      );

  Widget _footer() {
    final s = widget.surah;
    return Column(
      children: [
        _paper(const SizedBox(height: 10)),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (s > 1)
                FilledButton.tonalIcon(
                  onPressed: () => _goSurah(s - 1),
                  icon: const Icon(Icons.chevron_right),
                  label: Text(quran.getSurahNameArabic(s - 1)),
                )
              else
                const SizedBox(),
              if (s < quran.totalSurahCount)
                FilledButton.tonalIcon(
                  onPressed: () => _goSurah(s + 1),
                  icon: const Icon(Icons.chevron_left),
                  label: Text(quran.getSurahNameArabic(s + 1)),
                )
              else
                const SizedBox(),
            ],
          ),
        ),
      ],
    );
  }

  /// شريط السحب الجانبي للتمرير التلقائي السلس (اسحبه قليلًا للأسفل فتتحرك الآيات تلقائيًا، وأعده للأعلى للإيقاف)
  Widget _buildFastScroller() {
    return Positioned(
      right: 2,
      top: 12,
      bottom: 12,
      width: 26,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final trackH = max(1.0, constraints.maxHeight - 20);
          final thumbY = (_autoSlider * trackH).clamp(0.0, trackH);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) => _handleSideBarDrag(d.localPosition.dy, trackH),
            onVerticalDragUpdate: (d) => _handleSideBarDrag(d.localPosition.dy, trackH),
            onVerticalDragEnd: (_) => setState(() => _draggingBar = false),
            onVerticalDragCancel: () => setState(() => _draggingBar = false),
            onTapDown: (d) {
              _handleSideBarDrag(d.localPosition.dy, trackH);
              Future<void>.delayed(const Duration(milliseconds: 500), () {
                if (mounted) setState(() => _draggingBar = false);
              });
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // المسار العمودي الرفيع
                Positioned(
                  right: 11,
                  top: 8,
                  bottom: 8,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: kGreen.withValues(alpha: .28),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // الجزء المفعّل من المسار حسب سرعة التمرير التلقائي
                if (_isAutoScrolling)
                  Positioned(
                    right: 11,
                    top: 8,
                    height: thumbY,
                    child: Container(
                      width: 3,
                      decoration: BoxDecoration(
                        color: kGold,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                // المقبض الدائري البارز للتحكم بسرعة التمرير التلقائي
                Positioned(
                  right: 4,
                  top: thumbY,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: BoxDecoration(
                      color: _isAutoScrolling ? kGold : const Color(0xFFE91E63),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                    ),
                  ),
                ),
                // فقاعة توضّح سرعة التمرير التلقائي أثناء السحب
                if (_draggingBar)
                  Positioned(
                    right: 30,
                    top: (thumbY - 12).clamp(0.0, max(0.0, trackH - 28)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: kDeep,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: kGold),
                        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
                      ),
                      child: Text(
                        _isAutoScrolling ? 'تمرير تلقائي: ${_autoSpeedLabel()}' : 'إيقاف التمرير التلقائي',
                        style: TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final startIndex = widget.startAyah > 1 ? 1 + (widget.startAyah.clamp(1, _count) - 1) ~/ _chunk : 0;
    return Scaffold(
      backgroundColor: _t.outer,
      appBar: _fullScreen
          ? null
          : AppBar(
              title: Text('سورة ${quran.getSurahNameArabic(widget.surah)}'),
              actions: [
                ValueListenableBuilder<(int, int)?>(
                  valueListenable: QuranAudio.I.current,
                  builder: (_, cur, __) {
                    final mine = cur != null && cur.$1 == widget.surah;
                    return IconButton(
                      tooltip: mine ? 'تشغيل / إيقاف التلاوة' : 'استماع للسورة',
                      icon: Icon(mine ? Icons.headphones : Icons.headphones_outlined, color: mine ? kGold : null),
                      onPressed: _toggleAudio,
                    );
                  },
                ),
                IconButton(
                  tooltip: _hifzMode ? 'إنهاء وضع الحفظ' : 'وضع الحفظ المتقدم',
                  icon: Icon(_hifzMode ? Icons.visibility : Icons.psychology_outlined,
                      color: _hifzMode ? kGold : null),
                  onPressed: () {
                    haptic();
                    setState(() {
                      _hifzMode = !_hifzMode;
                      _revealed.clear();
                    });
                    toast(context,
                        _hifzMode ? 'وضع الحفظ مفعّل: اختر مستوى الإخفاء أو ابدأ التكرار والربط' : 'تم العودة لوضع القراءة');
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: 'خيارات القراءة',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (v) {
                    if (v == 'settings') _openSettings();
                    if (v == 'auto') _toggleAutoScroll();
                    if (v == 'full') _setFullScreen(true);
                    if (v == 'ayah') _askAyah();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'settings',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.tune),
                        title: Text('إعدادات القراءة والصوت'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'auto',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(_isAutoScrolling ? Icons.pause_circle_filled : Icons.play_circle_outline),
                        title: Text(_isAutoScrolling ? 'إيقاف التمرير التلقائي' : 'تشغيل التمرير التلقائي'),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'ayah',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.pin_drop_outlined),
                        title: Text('اذهب إلى آية'),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'full',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.fullscreen),
                        title: Text('ملء الشاشة'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
      body: SafeArea(
        top: _fullScreen,
        bottom: false,
        child: Centered(
          child: Column(
          children: [
            if (_hifzMode && !_fullScreen)
              Container(
                color: kDeep,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.psychology, color: kGold, size: 19),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'الحفظ (${arabicNumber(_revealed.length)}/${arabicNumber(_count)})',
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _openHifzRangeDialog,
                          icon: Icon(Icons.repeat, size: 16, color: kGold),
                          label: Text('تكرار وربط', style: TextStyle(color: kGold, fontSize: 12)),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => HifzQuizPage(
                                surah: widget.surah,
                                fromAyah: _hifzFrom,
                                toAyah: _hifzTo,
                              ),
                            ),
                          ),
                          icon: Icon(Icons.quiz, size: 16, color: kGold),
                          label: Text('تسميع', style: TextStyle(color: kGold, fontSize: 12)),
                        ),
                      ],
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (lvl, lbl) in [(0, 'إخفاء كلي'), (1, 'أول كلمة'), (2, 'أكمل الفراغ')])
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: ChoiceChip(
                                label: Text(lbl, style: const TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                                selected: _hifzHideLevel == lvl,
                                onSelected: (_) => setState(() {
                                  _hifzHideLevel = lvl;
                                  _revealed.clear();
                                }),
                              ),
                            ),
                          TextButton(
                            onPressed: () => setState(() {
                              if (_revealed.length == _count) {
                                _revealed.clear();
                              } else {
                                _revealed.addAll([for (var i = 1; i <= _count; i++) i]);
                              }
                            }),
                            child: Text(
                              _revealed.length == _count ? 'إخفاء الكل' : 'كشف الكل',
                              style: TextStyle(color: kGold, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  ScrollablePositionedList.builder(
                    itemScrollController: _scroll,
                    scrollOffsetController: _scrollOffset,
                    itemPositionsListener: _positions,
                    initialScrollIndex: startIndex,
                    itemCount: _chunks + 2,
                    itemBuilder: (_, i) {
                      if (i == 0) return _banner();
                      if (i == _chunks + 1) return _footer();
                      return _chunkItem(i - 1);
                    },
                  ),
                  // شريط السحب السريع بجانب الآيات
                  _buildFastScroller(),
                  if (_fullScreen)
                    Positioned(
                      left: 12,
                      top: MediaQuery.paddingOf(context).top + 8,
                      child: FloatingActionButton.small(
                        backgroundColor: kDeep.withValues(alpha: .85),
                        foregroundColor: kGold,
                        tooltip: 'إنهاء ملء الشاشة',
                        onPressed: () => _setFullScreen(false),
                        child: const Icon(Icons.fullscreen_exit),
                      ),
                    ),
                ],
              ),
            ),
            if (!_fullScreen) AudioBar(surah: widget.surah),
          ],
        ),
        ),
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) * .38;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * pi / 8;
      final p = c + Offset(cos(a), sin(a)) * (i.isEven ? r : r * .7);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = kGold.withValues(alpha: .18));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = kGold,
    );
    canvas.drawCircle(c, r * .28, Paint()..color = kGold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
