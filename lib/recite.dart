import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'hifz.dart';
import 'main.dart';
import 'quran_page.dart';

// ======================= محرك المطابقة =======================

enum WordState { pending, correct, wrong, missed }

String _letters(String s) => normalizeAr(s).replaceAll(RegExp(r'[^ء-ي]'), '');

int _lev(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// مطابقة متسامحة: برنامج التعرف على الكلام يكتب بعض الكلمات بإملاء مختلف قليلًا عن المصحف.
bool wordsMatch(String target, String spoken) {
  if (target == spoken) return true;
  final longest = max(target.length, spoken.length);
  if (longest <= 3) return false;
  final allowed = longest >= 8 ? 2 : 1;
  return _lev(target, spoken) <= allowed;
}

class AlignResult {
  AlignResult(this.states, this.heard, this.upto);
  final List<WordState> states;
  final List<String?> heard;

  /// عدد كلمات النص التي بلغها القارئ.
  final int upto;
}

/// محاذاة (Needleman–Wunsch) بين كلمات النص وكلمات التلاوة المسموعة:
/// تطابق = صحيح، استبدال = خطأ، حذف = كلمة منسية، إضافة = كلمة زائدة تُتجاهل.
AlignResult alignRecitation(List<String> target, List<String> spoken) {
  final n = target.length;
  final m = spoken.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 1; i <= n; i++) {
    dp[i][0] = i;
  }
  for (var j = 1; j <= m; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final sub = dp[i - 1][j - 1] + (wordsMatch(target[i - 1], spoken[j - 1]) ? 0 : 1);
      dp[i][j] = min(sub, min(dp[i - 1][j] + 1, dp[i][j - 1] + 1));
    }
  }
  // التلاوة قد تتوقف في أي نقطة: نختار أقل كلفة مع تفضيل الأبعد
  var best = 0;
  var bestScore = dp[0][m] * 100000;
  for (var i = 1; i <= n; i++) {
    final score = dp[i][m] * 100000 - i;
    if (score < bestScore) {
      bestScore = score;
      best = i;
    }
  }
  final states = List<WordState>.filled(n, WordState.pending);
  final heard = List<String?>.filled(n, null);
  var i = best;
  var j = m;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0) {
      final ok = wordsMatch(target[i - 1], spoken[j - 1]);
      if (dp[i][j] == dp[i - 1][j - 1] + (ok ? 0 : 1)) {
        states[i - 1] = ok ? WordState.correct : WordState.wrong;
        if (!ok) heard[i - 1] = spoken[j - 1];
        i--;
        j--;
        continue;
      }
    }
    if (i > 0 && dp[i][j] == dp[i - 1][j] + 1) {
      states[i - 1] = WordState.missed;
      i--;
    } else {
      j--;
    }
  }
  return AlignResult(states, heard, best);
}

// ======================= شاشة الإعداد =======================

class ReciteSetupPage extends StatefulWidget {
  const ReciteSetupPage({super.key, this.surah = 1, this.fromAyah = 1, this.toAyah});

  final int surah;
  final int fromAyah;
  final int? toAyah;

  @override
  State<ReciteSetupPage> createState() => _ReciteSetupPageState();
}

class _ReciteSetupPageState extends State<ReciteSetupPage> {
  late int _surah = widget.surah;
  late int _from = widget.fromAyah;
  late int _to = widget.toAyah ?? quran.getVerseCount(widget.surah);
  bool _hide = true;

  int get _total => quran.getVerseCount(_surah);

  void _clamp() {
    _from = min(max(_from, 1), _total);
    _to = min(max(_to, _from), _total);
  }

  @override
  Widget build(BuildContext context) {
    _clamp();
    return Scaffold(
      appBar: AppBar(title: const Text('التسميع الصوتي')),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: kGreen.withValues(alpha: .12),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'اقرأ من حفظك بصوتك، وسيستمع التطبيق ويطابق تلاوتك مع المصحف: '
                  'الكلمة الصحيحة تظهر خضراء، والخطأ أحمر، والكلمة المنسية برتقالية. '
                  'يحتاج إذن المايكروفون، وغالبًا اتصالًا بالإنترنت للتعرف على العربية.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _surah,
              decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder()),
              items: [
                for (var s = 1; s <= 114; s++)
                  DropdownMenuItem(value: s, child: Text('${arabicNumber(s)} • ${quran.getSurahNameArabic(s)}')),
              ],
              onChanged: (v) => setState(() {
                _surah = v ?? 1;
                _from = 1;
                _to = min(_total, 10);
              }),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('from$_surah'),
                    initialValue: _from,
                    decoration: const InputDecoration(labelText: 'من الآية', border: OutlineInputBorder()),
                    items: [for (var a = 1; a <= _total; a++) DropdownMenuItem(value: a, child: Text(arabicNumber(a)))],
                    onChanged: (v) => setState(() {
                      _from = v ?? 1;
                      if (_to < _from) _to = _from;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('to$_surah$_from$_to'),
                    initialValue: _to,
                    decoration: const InputDecoration(labelText: 'إلى الآية', border: OutlineInputBorder()),
                    items: [
                      for (var a = _from; a <= _total; a++) DropdownMenuItem(value: a, child: Text(arabicNumber(a))),
                    ],
                    onChanged: (v) => setState(() => _to = v ?? _from),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('إخفاء النص (اختبار حفظ)'),
              subtitle: const Text('تظهر الكلمة بعد أن تقرأها صحيحة. أوقفه لتقرأ والنص أمامك.'),
              value: _hide,
              onChanged: (v) => setState(() => _hide = v),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RecitePage(surah: _surah, fromAyah: _from, toAyah: _to, hideText: _hide),
                ),
              ),
              icon: const Icon(Icons.mic),
              label: const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('ابدأ التسميع')),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= شاشة التسميع =======================

class _TargetWord {
  _TargetWord(this.text, this.norm, this.ayah);
  final String text;
  final String norm;
  final int ayah;
}

class RecitePage extends StatefulWidget {
  const RecitePage({
    super.key,
    required this.surah,
    required this.fromAyah,
    required this.toAyah,
    this.hideText = true,
  });

  final int surah;
  final int fromAyah;
  final int toAyah;
  final bool hideText;

  @override
  State<RecitePage> createState() => _RecitePageState();
}

class _RecitePageState extends State<RecitePage> {
  final stt.SpeechToText _stt = stt.SpeechToText();
  final List<_TargetWord> _words = [];
  final List<String> _committed = [];
  List<String> _partial = [];
  late List<WordState> _states;
  late List<String?> _heard;
  int _upto = 0;
  int _hints = 0;
  int? _hintIndex;
  Timer? _hintTimer;

  bool _ready = false;
  bool _active = false;
  bool _finished = false;
  late bool _hide = widget.hideText;
  String? _locale;
  String? _error;
  final GlobalKey _curKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    for (var a = widget.fromAyah; a <= widget.toAyah; a++) {
      for (final w in cleanVerse(widget.surah, a).split(RegExp(r'\s+'))) {
        final norm = _letters(w);
        if (norm.isEmpty) continue;
        _words.add(_TargetWord(w, norm, a));
      }
    }
    _states = List.filled(_words.length, WordState.pending);
    _heard = List.filled(_words.length, null);
    WakelockPlus.enable();
    _init();
  }

  @override
  void dispose() {
    _active = false;
    _hintTimer?.cancel();
    _stt.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final ok = await _stt.initialize(onError: _onError, onStatus: _onStatus);
      if (!ok) {
        _fail('التعرف على الكلام غير متاح. تأكد من منح إذن المايكروفون وتثبيت خدمة Google للصوت.');
        return;
      }
      final locales = await _stt.locales();
      stt.LocaleName? pick;
      for (final l in locales) {
        final id = l.localeId.toLowerCase().replaceAll('-', '_');
        if (id == 'ar_sa') {
          pick = l;
          break;
        }
        if (id.startsWith('ar') && pick == null) pick = l;
      }
      if (pick == null) {
        _fail('اللغة العربية غير متوفرة في خدمة التعرف على الصوت بجهازك. ثبّت حزمة العربية من إعدادات Google.');
        return;
      }
      _locale = pick.localeId;
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      _fail('تعذّر تشغيل التعرف على الكلام على هذا الجهاز.');
    }
  }

  void _fail(String msg) {
    if (mounted) setState(() => _error = msg);
  }

  void _onStatus(String status) {
    if (!_active || _finished) return;
    if (status == 'done' || status == 'notListening') {
      _commitPartial();
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && _active && !_finished && !_stt.isListening) _listen();
      });
    }
  }

  void _onError(SpeechRecognitionError e) {
    if (!_active || _finished) return;
    final id = e.errorMsg;
    if (id == 'error_permission' || id == 'error_audio') {
      _active = false;
      _fail('لا يوجد إذن للمايكروفون. فعّله من إعدادات الجهاز.');
      return;
    }
    if (id == 'error_network' || id == 'error_network_timeout' || id == 'error_server') {
      _active = false;
      _fail('التعرف على العربية يحتاج اتصالًا بالإنترنت. تحقق من الاتصال ثم أعد المحاولة.');
      return;
    }
    // no_match / speech_timeout: صمت أو كلام غير مفهوم، نعيد الاستماع تلقائيًا
  }

  Future<void> _listen() async {
    if (!_ready || !mounted) return;
    try {
      await _stt.listen(
        onResult: _onResult,
        localeId: _locale,
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(minutes: 2),
          pauseFor: const Duration(seconds: 10),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (_) {
      _fail('تعذّر بدء الاستماع');
    }
  }

  List<String> _split(String text) =>
      text.split(RegExp(r'\s+')).map(_letters).where((w) => w.isNotEmpty).toList();

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted) return;
    final words = _split(r.recognizedWords);
    if (r.finalResult) {
      _committed.addAll(words);
      _partial = [];
    } else {
      _partial = words;
    }
    _recompute();
  }

  void _commitPartial() {
    if (_partial.isNotEmpty) {
      _committed.addAll(_partial);
      _partial = [];
      _recompute();
    }
  }

  void _recompute() {
    final res = alignRecitation([for (final w in _words) w.norm], [..._committed, ..._partial]);
    if (!mounted) return;
    setState(() {
      _states = res.states;
      _heard = res.heard;
      _upto = res.upto;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _curKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: .4);
    });
    if (!_finished && _words.isNotEmpty && _upto >= _words.length) _finish();
  }

  Future<void> _toggle() async {
    if (!_ready) return;
    if (_active) {
      _active = false;
      await _stt.stop();
      _commitPartial();
      if (mounted) setState(() {});
    } else {
      if (_finished) _reset();
      _active = true;
      setState(() {});
      await _listen();
    }
  }

  void _reset() {
    _committed.clear();
    _partial = [];
    _hints = 0;
    _finished = false;
    _states = List.filled(_words.length, WordState.pending);
    _heard = List.filled(_words.length, null);
    _upto = 0;
  }

  void _hint() {
    final int idx = min(_upto, max(0, _words.length - 1));
    _hints++;
    _hintTimer?.cancel();
    setState(() => _hintIndex = idx);
    _hintTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hintIndex = null);
    });
  }

  int _count(WordState s) => _states.where((e) => e == s).length;

  Future<void> _finish() async {
    _finished = true;
    _active = false;
    await _stt.stop();
    if (!mounted) return;
    final total = _words.length;
    final correct = _count(WordState.correct);
    final pct = total == 0 ? 0 : (correct * 100 / total).round();
    final canSave = pct >= 90 && widget.fromAyah == 1;
    final save = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(pct >= 90 ? 'ما شاء الله، أحسنت!' : 'انتهى التسميع'),
        content: Text(
          'الدقة: ${arabicNumber(pct)}٪\n'
          'صحيحة: ${arabicNumber(correct)} من ${arabicNumber(total)} كلمة\n'
          'أخطاء: ${arabicNumber(_count(WordState.wrong))} • منسية: ${arabicNumber(_count(WordState.missed))}\n'
          'تلميحات مستخدمة: ${arabicNumber(_hints)}',
        ),
        actions: [
          if (canSave)
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('تسجيل كمراجعة ناجحة')),
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إغلاق')),
        ],
      ),
    );
    if (save == true) {
      await HifzStore.markReviewed(widget.surah, passed: true, testedAyahs: widget.toAyah);
      if (mounted) toast(context, 'تم تسجيل المراجعة في سجل الحفظ');
    }
    if (mounted) setState(() {});
  }

  Widget _wordChip(int i, ColorScheme scheme) {
    final w = _words[i];
    final st = _states[i];
    final isCurrent = i == _upto && !_finished;
    final hinted = _hintIndex == i;
    final show = !_hide || st != WordState.pending || hinted;
    Color? fg;
    Color? bg;
    switch (st) {
      case WordState.correct:
        fg = Colors.green.shade700;
      case WordState.wrong:
        fg = Colors.red.shade700;
        bg = Colors.red.withValues(alpha: .12);
      case WordState.missed:
        fg = Colors.orange.shade800;
        bg = Colors.orange.withValues(alpha: .14);
      case WordState.pending:
        fg = scheme.onSurface;
    }
    final style = TextStyle(fontFamily: kQuranFont, fontSize: 26, height: 1.9, color: fg);
    Widget child;
    if (show) {
      child = Text(w.text, style: style);
    } else {
      child = Container(
        width: max(26.0, w.norm.length * 9.0),
        height: 12,
        margin: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: scheme.onSurface.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(6),
        ),
      );
    }
    final chip = Container(
      key: isCurrent ? _curKey : null,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: hinted ? kGold.withValues(alpha: .3) : bg,
        borderRadius: BorderRadius.circular(8),
        border: isCurrent ? Border(bottom: BorderSide(color: kGold, width: 2.5)) : null,
      ),
      child: child,
    );
    if (st == WordState.wrong && _heard[i] != null) {
      return GestureDetector(
        onTap: () => toast(context, 'سُمعت: ${_heard[i]}'),
        child: chip,
      );
    }
    return chip;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = _words.length;
    final correct = _count(WordState.correct);
    final wrong = _count(WordState.wrong);
    final missed = _count(WordState.missed);

    final items = <Widget>[];
    for (var i = 0; i < _words.length; i++) {
      items.add(_wordChip(i, scheme));
      final endOfAyah = i == _words.length - 1 || _words[i + 1].ayah != _words[i].ayah;
      if (endOfAyah) {
        items.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('﴿${arabicNumber(_words[i].ayah)}﴾',
              style: TextStyle(fontFamily: kQuranFont, fontSize: 22, height: 1.9, color: kGold)),
        ));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('تسميع سورة ${quran.getSurahNameArabic(widget.surah)}'),
        actions: [
          IconButton(
            tooltip: _hide ? 'إظهار النص' : 'إخفاء النص',
            icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _hide = !_hide),
          ),
          IconButton(
            tooltip: 'إعادة من البداية',
            icon: const Icon(Icons.restart_alt),
            onPressed: () async {
              if (_active) await _toggle();
              setState(_reset);
            },
          ),
        ],
      ),
      body: Centered(
        child: Column(
          children: [
            LinearProgressIndicator(value: total == 0 ? 0 : _upto / total, color: kGold, minHeight: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(Icons.check, size: 16, color: Colors.green),
                    label: Text('صحيحة ${arabicNumber(correct)}'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: Text('أخطاء ${arabicNumber(wrong)}'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.remove_circle_outline, size: 16, color: Colors.orange),
                    label: Text('منسية ${arabicNumber(missed)}'),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Wrap(
                  alignment: WrapAlignment.start,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 2,
                  children: items,
                ),
              ),
            ),
            if (_active && _partial.isNotEmpty)
              Container(
                width: double.infinity,
                color: scheme.surfaceContainerHighest,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Text('أسمعك: ${_partial.join(' ')}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant)),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _words.isEmpty ? null : _hint,
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('تلميح'),
                    ),
                    const SizedBox(width: 20),
                    FloatingActionButton.large(
                      heroTag: 'reciteMic',
                      backgroundColor: _active ? Colors.red : kGreen,
                      foregroundColor: Colors.white,
                      onPressed: _ready ? _toggle : null,
                      child: _ready
                          ? Icon(_active ? Icons.stop : Icons.mic, size: 40)
                          : (_error != null
                              ? const Icon(Icons.mic_off, size: 36)
                              : const CircularProgressIndicator(color: Colors.white)),
                    ),
                    const SizedBox(width: 20),
                    Flexible(
                      child: Text(_active ? 'أستمع إليك...' : (_ready ? 'اضغط للبدء' : ''),
                          overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant)),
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
