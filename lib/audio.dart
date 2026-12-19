import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'prayer_times.dart';
import 'quran_page.dart';

// ---------- قرّاء الآية بآية (everyayah.com — مصحف كامل للحفظ والتكرار) ----------
class Reciter {
  const Reciter(this.name, this.folder, {this.tag = 'مرتّل'});
  final String name;
  final String folder;
  final String tag;
}

const kReciters = <Reciter>[
  Reciter('مشاري راشد العفاسي', 'Alafasy_128kbps'),
  Reciter('ياسر الدوسري', 'Yasser_Ad-Dussary_128kbps'),
  Reciter('ماهر المعيقلي', 'MaherAlMuaiqly128kbps'),
  Reciter('عبد الباسط عبد الصمد', 'Abdul_Basit_Murattal_192kbps'),
  Reciter('عبد الباسط عبد الصمد', 'Abdul_Basit_Mujawwad_128kbps', tag: 'مجوّد'),
  Reciter('محمود خليل الحصري', 'Husary_128kbps'),
  Reciter('محمود خليل الحصري (المعلّم)', 'Husary_Muallim_128kbps', tag: 'للحفظ'),
  Reciter('محمد صديق المنشاوي', 'Minshawy_Murattal_128kbps'),
  Reciter('محمد صديق المنشاوي', 'Minshawy_Mujawwad_192kbps', tag: 'مجوّد'),
  Reciter('محمد صديق المنشاوي (المعلّم)', 'Minshawy_Teacher_128kbps', tag: 'للحفظ'),
  Reciter('عبد الرحمن السديس', 'Abdurrahmaan_As-Sudais_192kbps'),
  Reciter('سعود الشريم', 'Saood_ash-Shuraym_128kbps'),
  Reciter('سعد الغامدي', 'Ghamadi_40kbps'),
  Reciter('ناصر القطامي', 'Nasser_Alqatami_128kbps'),
  Reciter('أحمد بن علي العجمي', 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net'),
  Reciter('فارس عبّاد', 'Fares_Abbad_64kbps'),
  Reciter('محمد أيوب', 'Muhammad_Ayyoub_128kbps'),
  Reciter('علي جابر', 'Ali_Jaber_64kbps'),
  Reciter('علي الحذيفي', 'Hudhaify_128kbps'),
  Reciter('أبو بكر الشاطري', 'Abu_Bakr_Ash-Shaatree_128kbps'),
  Reciter('خالد القحطاني', 'Khaalid_Abdullaah_al-Qahtaanee_192kbps'),
  Reciter('محمد جبريل', 'Muhammad_Jibreel_128kbps'),
  Reciter('صلاح بو خاطر', 'Salaah_AbdulRahman_Bukhatir_128kbps'),
  Reciter('أيمن سويد (تجويد)', 'Ayman_Sowaid_64kbps', tag: 'للحفظ'),
];

// ---------- قرّاء السورة الكاملة (mp3quran.net API + تلاوات خاشعة) ----------
class SurahReciter {
  const SurahReciter({
    required this.id,
    required this.name,
    required this.server,
    required this.surahs,
    this.moshafName = 'حفص عن عاصم',
    this.directUrls,
  });
  final String id;
  final String name;
  final String server;
  final Set<int> surahs; // فارغة تعني كل الـ ١١٤ سورة
  final String moshafName;
  final Map<int, String>? directUrls;

  bool hasSurah(int s) => (directUrls != null && directUrls!.isNotEmpty)
      ? directUrls!.containsKey(s)
      : (surahs.isEmpty || surahs.contains(s));

  String surahUrl(int s) {
    final d = directUrls?[s];
    if (d != null && d.isNotEmpty) return d;
    final base = server.endsWith('/') ? server : '$server/';
    return '$base${_pad(s, 3)}.mp3';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'server': server,
        'surahs': surahs.toList(),
        'moshafName': moshafName,
        if (directUrls != null && directUrls!.isNotEmpty)
          'directUrls': directUrls!.map((k, v) => MapEntry('$k', v)),
      };

  static SurahReciter? fromJson(Map<String, dynamic> m) {
    final server = (m['server'] as String?) ?? '';
    final name = (m['name'] as String?) ?? '';
    if (server.isEmpty || name.isEmpty) return null;
    final rawSurahs = (m['surahs'] as List?)?.map((e) => (e as num).toInt()).toSet() ?? <int>{};
    Map<int, String>? direct;
    if (m['directUrls'] is Map) {
      direct = {};
      (m['directUrls'] as Map).forEach((k, v) {
        final s = int.tryParse(k.toString());
        if (s != null && v is String && v.isNotEmpty) direct![s] = v;
      });
    }
    return SurahReciter(
      id: (m['id'] ?? name).toString(),
      name: name,
      server: server,
      surahs: rawSurahs,
      moshafName: (m['moshafName'] as String?) ?? 'حفص عن عاصم',
      directUrls: direct,
    );
  }
}

/// قرّاء مدمجون بروابط موثوقة خارج mp3quran API (عبد الرحمن مسعد وشريف مصطفى)
const kAbdulrahmanMossad = SurahReciter(
  id: 'curated_abdulrahman_mossad',
  name: 'عبد الرحمن مسعد',
  server: 'https://archive.org/download/010_20221110/',
  surahs: {10, 19, 23, 29, 32, 49, 73, 78, 87, 88, 100, 107},
  moshafName: 'تلاوات مختارة • حفص عن عاصم',
);

const _kSherifArchiveId = '20240226_20240226_2202';

Future<SurahReciter?> _fetchSherifMostafa() async {
  final cached = prefs.getString('curated_sherif_json');
  if (cached != null && cached.isNotEmpty) {
    try {
      final r = SurahReciter.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      if (r != null && (r.directUrls?.isNotEmpty ?? false)) return r;
    } catch (_) {}
  }
  try {
    final res = await http
        .get(Uri.parse('https://archive.org/metadata/$_kSherifArchiveId'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final files = (data['files'] as List?) ?? const [];
      final urls = <int, String>{};
      final re = RegExp(r'^(\d{3})s');
      for (final f in files) {
        if (f is! Map) continue;
        final name = (f['name'] as String?) ?? '';
        if (!name.toLowerCase().endsWith('.mp3')) continue;
        final m = re.firstMatch(name);
        if (m == null) continue;
        final surahNum = int.tryParse(m.group(1)!);
        if (surahNum == null || surahNum < 1 || surahNum > 114) continue;
        urls.putIfAbsent(
          surahNum,
          () => 'https://archive.org/download/$_kSherifArchiveId/${Uri.encodeComponent(name)}',
        );
      }
      if (urls.isNotEmpty) {
        final rec = SurahReciter(
          id: 'curated_sherif_mostafa',
          name: 'شريف مصطفى',
          server: 'https://archive.org/download/$_kSherifArchiveId/',
          surahs: urls.keys.toSet(),
          moshafName: 'تلاوات خاشعة مختارة • حفص عن عاصم',
          directUrls: urls,
        );
        await prefs.setString('curated_sherif_json', jsonEncode(rec.toJson()));
        return rec;
      }
    }
  } catch (_) {}
  return null;
}

/// جلب وتخزين قائمة قرّاء mp3quran.net (أكثر من ٢٥٠ قارئًا بينهم إسلام صبحي، هزاع البلوشي،
/// إدريس أبكر، خالد الجليل، بندر بليلة، رعد الكردي، وديع اليمني، منصور السالمي، وغيرهم)
class Mp3QuranDirectory {
  static List<SurahReciter>? _cache;

  static Future<List<SurahReciter>> _withCurated(List<SurahReciter> base) async {
    final curated = <SurahReciter>[kAbdulrahmanMossad];
    final sherif = await _fetchSherifMostafa();
    if (sherif != null) curated.add(sherif);
    final ids = curated.map((e) => e.id).toSet();
    final filtered = base.where((r) => !ids.contains(r.id)).toList();
    return [...curated, ...filtered];
  }

  static Future<List<SurahReciter>> fetch({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null && _cache!.isNotEmpty) return _cache!;
    if (!forceRefresh) {
      final saved = prefs.getString('mp3q_cache');
      if (saved != null && saved.isNotEmpty) {
        try {
          final list = (jsonDecode(saved) as List)
              .map((e) => SurahReciter.fromJson(Map<String, dynamic>.from(e as Map)))
              .whereType<SurahReciter>()
              .toList();
          if (list.isNotEmpty) {
            _cache = await _withCurated(list);
            return _cache!;
          }
        } catch (_) {}
      }
    }

    try {
      final res = await http
          .get(Uri.parse('https://www.mp3quran.net/api/v3/reciters?language=ar'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final reciters = (data['reciters'] as List?) ?? const [];
        final out = <SurahReciter>[];
        for (final item in reciters) {
          final m = item as Map<String, dynamic>;
          final name = (m['name'] as String?)?.trim() ?? '';
          final id = (m['id'] ?? '').toString();
          final moshafs = (m['moshaf'] as List?) ?? const [];
          if (name.isEmpty || moshafs.isEmpty) continue;
          // اختيار أول مصحف مرتّل أو أكبر عدد سور
          Map<String, dynamic> best = moshafs.first as Map<String, dynamic>;
          for (final mf in moshafs) {
            final mm = mf as Map<String, dynamic>;
            if (((mm['surah_total'] as num?) ?? 0) > ((best['surah_total'] as num?) ?? 0)) {
              best = mm;
            }
          }
          final server = (best['server'] as String?)?.trim() ?? '';
          if (server.isEmpty) continue;
          final surahStr = (best['surah_list'] as String?) ?? '';
          final surahs = surahStr
              .split(',')
              .map((e) => int.tryParse(e.trim()))
              .whereType<int>()
              .toSet();
          out.add(SurahReciter(
            id: id,
            name: name,
            server: server,
            surahs: surahs,
            moshafName: (best['name'] as String?)?.trim() ?? 'حفص عن عاصم',
          ));
        }
        if (out.isNotEmpty) {
          final merged = await _withCurated(out);
          _cache = merged;
          await prefs.setString('mp3q_cache', jsonEncode(out.map((e) => e.toJson()).toList()));
          return merged;
        }
      }
    } catch (_) {}
    if (_cache != null && _cache!.isNotEmpty) return _cache!;
    return _withCurated(const []);
  }
}

int get reciterIdx => (prefs.getInt('reciter') ?? 0).clamp(0, kReciters.length - 1);
Reciter get currentReciter => kReciters[reciterIdx];

bool get isSurahReciterActive => (prefs.getString('surah_reciter_json') ?? '').isNotEmpty;

SurahReciter? get activeSurahReciter {
  final raw = prefs.getString('surah_reciter_json');
  if (raw == null || raw.isEmpty) return null;
  try {
    return SurahReciter.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

String get currentReciterDisplayName => activeSurahReciter?.name ?? currentReciter.name;

Future<void> selectAyahReciter(int idx) async {
  await prefs.setInt('reciter', idx.clamp(0, kReciters.length - 1));
  await prefs.remove('surah_reciter_json');
}

Future<void> selectSurahReciter(SurahReciter r) async {
  await prefs.setString('surah_reciter_json', jsonEncode(r.toJson()));
}

String _pad(int n, int w) => n.toString().padLeft(w, '0');
String _normReciter(String s) =>
    normalizeAr(s).replaceAll('عبد ', 'عبد').replaceAll(RegExp(r'\s+'), ' ').trim();
String ayahFileName(int s, int a) => '${_pad(s, 3)}${_pad(a, 3)}.mp3';
String ayahUrl(Reciter r, int s, int a) => 'https://everyayah.com/data/${r.folder}/${ayahFileName(s, a)}';

// ---------- المشغّل ----------
class QuranAudio {
  QuranAudio._();
  static final QuranAudio I = QuranAudio._();

  late final AudioPlayer player = AudioPlayer();

  /// (سورة، آية) الجاري تشغيلها.
  /// الآية 0 = البسملة. الآية -1 = تشغيل سورة كاملة (من قرّاء mp3quran). null = لا يوجد تشغيل.
  final ValueNotifier<(int, int)?> current = ValueNotifier<(int, int)?>(null);
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);
  final ValueNotifier<DateTime?> sleepAt = ValueNotifier<DateTime?>(null);

  /// (سورة، نسبة التقدّم) أثناء التحميل.
  final ValueNotifier<(int, double)?> download = ValueNotifier<(int, double)?>(null);
  final ValueNotifier<int> filesTick = ValueNotifier<int>(0);

  List<(int, int)> _queue = const [];
  Directory? _root;
  Timer? _sleep;
  Timer? _pauseTimer;
  int _hifzPauseSeconds = 0;
  int? _lastIndex;
  bool _cancelDownload = false;
  bool _inited = false;
  String? _playingReciterName;
  int? _sleepMinutes;

  String get playingReciterName => _playingReciterName ?? currentReciterDisplayName;
  int? get sleepMinutes => _sleepMinutes;

  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    try {
      final docs = await getApplicationDocumentsDirectory();
      _root = Directory('${docs.path}/audio');
    } catch (_) {}
    player.currentIndexStream.listen((i) {
      if (i == null || i < 0 || i >= _queue.length) return;
      final prevIdx = _lastIndex;
      _lastIndex = i;
      current.value = _queue[i];
      // فترة الصمت للترديد في وضع الحفظ
      if (_hifzPauseSeconds > 0 && prevIdx != null && prevIdx != i && player.playing) {
        _pauseTimer?.cancel();
        unawaited(player.pause());
        _pauseTimer = Timer(Duration(seconds: _hifzPauseSeconds), () {
          if (current.value != null) unawaited(player.play());
        });
      }
    });
    player.processingStateStream.listen((st) {
      if (st == ProcessingState.completed) {
        _hifzPauseSeconds = 0;
        _pauseTimer?.cancel();
        _playingReciterName = null;
        current.value = null;
        unawaited(player.stop());
      }
    });
    player.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace st) {
      error.value = 'تعذّر تشغيل التلاوة. تحقق من الاتصال بالإنترنت أو حمّل السورة أولًا.';
    });
  }

  // ----- الإعدادات -----
  int get repeatEach => (prefs.getInt('au_rep') ?? 1).clamp(1, 10);
  double get speed => prefs.getDouble('au_speed') ?? 1.0;
  bool get loopSurah => prefs.getBool('au_loop') ?? false;

  // ----- الملفات المحلية -----
  File? _file(Reciter r, int s, int a) {
    final root = _root;
    if (root == null) return null;
    return File('${root.path}/${r.folder}/${ayahFileName(s, a)}');
  }

  File? _surahFile(SurahReciter r, int s) {
    final root = _root;
    if (root == null) return null;
    return File('${root.path}/sr_${r.id}/${_pad(s, 3)}.mp3');
  }

  bool _hasLocal(Reciter r, int s, int a) {
    final f = _file(r, s, a);
    return f != null && f.existsSync() && f.lengthSync() > 1000;
  }

  bool _hasLocalSurah(SurahReciter r, int s) {
    final f = _surahFile(r, s);
    return f != null && f.existsSync() && f.lengthSync() > 5000;
  }

  bool isDownloaded(int surah) {
    final sr = activeSurahReciter;
    if (sr != null) return _hasLocalSurah(sr, surah);
    final r = currentReciter;
    for (var a = 1; a <= quran.getVerseCount(surah); a++) {
      if (!_hasLocal(r, surah, a)) return false;
    }
    return true;
  }

  // ----- التشغيل العادي -----
  Future<void> play(int surah, {int from = 1}) async {
    _hifzPauseSeconds = 0;
    _pauseTimer?.cancel();
    _lastIndex = null;
    error.value = null;

    final sr = activeSurahReciter;
    if (sr != null) {
      await _playFullSurah(sr, surah);
      return;
    }

    final r = currentReciter;
    final count = quran.getVerseCount(surah);
    final rep = repeatEach;
    final surahName = quran.getSurahNameArabic(surah);
    final entries = <(int, int)>[];
    final sources = <AudioSource>[];

    void add(int fileSurah, int fileAyah, int shownAyah, String title) {
      final tag = MediaItem(
        id: '${r.folder}/${ayahFileName(fileSurah, fileAyah)}#${sources.length}',
        album: 'سورة $surahName',
        title: title,
        artist: r.name,
      );
      final local = _file(r, fileSurah, fileAyah);
      final Uri uri = (local != null && _hasLocal(r, fileSurah, fileAyah))
          ? Uri.file(local.path)
          : Uri.parse(ayahUrl(r, fileSurah, fileAyah));
      sources.add(AudioSource.uri(uri, tag: tag));
      entries.add((surah, shownAyah));
    }

    if (from <= 1 && surah != 1 && surah != 9) add(1, 1, 0, 'البسملة');
    for (var a = from.clamp(1, count); a <= count; a++) {
      for (var k = 0; k < rep; k++) {
        add(surah, a, a, 'سورة $surahName - الآية ${arabicNumber(a)}');
      }
    }

    _queue = entries;
    _playingReciterName = r.name;
    try {
      // ignore: deprecated_member_use
      final playlist = ConcatenatingAudioSource(children: sources, useLazyPreparation: true);
      await player.setAudioSource(playlist, initialIndex: 0);
      await player.setSpeed(speed);
      await player.setLoopMode(loopSurah ? LoopMode.all : LoopMode.off);
      current.value = entries.first;
      unawaited(player.play());
    } catch (e) {
      error.value = 'تعذّر تشغيل التلاوة. تحقق من الاتصال بالإنترنت أو حمّل السورة أولًا.';
    }
  }

  Future<void> _playFullSurah(SurahReciter sr, int surah) async {
    final surahName = quran.getSurahNameArabic(surah);
    if (!sr.hasSurah(surah)) {
      error.value = 'سورة $surahName غير مسجّلة بصوت ${sr.name}. يمكنك التبديل لقارئ آخر من قائمة القرّاء.';
      return;
    }
    final local = _surahFile(sr, surah);
    final Uri uri = (local != null && _hasLocalSurah(sr, surah))
        ? Uri.file(local.path)
        : Uri.parse(sr.surahUrl(surah));
    final tag = MediaItem(
      id: 'sr_${sr.id}_${_pad(surah, 3)}',
      album: 'نور القرآن',
      title: 'سورة $surahName',
      artist: sr.name,
    );
    _queue = [(surah, -1)];
    _playingReciterName = sr.name;
    try {
      await player.setAudioSource(AudioSource.uri(uri, tag: tag));
      await player.setSpeed(speed);
      await player.setLoopMode(loopSurah ? LoopMode.one : LoopMode.off);
      current.value = (surah, -1);
      unawaited(player.play());
    } catch (_) {
      error.value = 'تعذّر تشغيل سورة $surahName بصوت ${sr.name}. تحقق من الاتصال بالإنترنت.';
    }
  }

  // ----- تشغيل نطاق آيات للحفظ والتكرار والربط -----
  Future<void> playHifzRange(
    int surah, {
    required int from,
    required int to,
    int repeatAyah = 3,
    int repeatRange = 2,
    int pauseSeconds = 0,
  }) async {
    _pauseTimer?.cancel();
    _lastIndex = null;
    error.value = null;
    _hifzPauseSeconds = pauseSeconds.clamp(0, 15);

    final r = currentReciter;
    final count = quran.getVerseCount(surah);
    final start = from.clamp(1, count);
    final end = to.clamp(start, count);
    final surahName = quran.getSurahNameArabic(surah);
    final entries = <(int, int)>[];
    final sources = <AudioSource>[];

    void addAyah(int a, String suffix) {
      final tag = MediaItem(
        id: 'hifz_${r.folder}/${ayahFileName(surah, a)}#${sources.length}',
        album: 'حفظ سورة $surahName',
        title: 'الآية ${arabicNumber(a)} $suffix',
        artist: r.name,
      );
      final local = _file(r, surah, a);
      final Uri uri = (local != null && _hasLocal(r, surah, a))
          ? Uri.file(local.path)
          : Uri.parse(ayahUrl(r, surah, a));
      sources.add(AudioSource.uri(uri, tag: tag));
      entries.add((surah, a));
    }

    // ١) تكرار كل آية بمفردها
    for (var a = start; a <= end; a++) {
      for (var k = 0; k < repeatAyah.clamp(1, 10); k++) {
        addAyah(a, '(تكرار ${arabicNumber(k + 1)})');
      }
    }
    // ٢) ربط المقطع كاملًا
    for (var rep = 0; rep < repeatRange.clamp(0, 10); rep++) {
      for (var a = start; a <= end; a++) {
        addAyah(a, '(ربط المقطع)');
      }
    }

    _queue = entries;
    _playingReciterName = r.name;
    try {
      // ignore: deprecated_member_use
      final playlist = ConcatenatingAudioSource(children: sources, useLazyPreparation: true);
      await player.setAudioSource(playlist, initialIndex: 0);
      await player.setSpeed(speed);
      await player.setLoopMode(LoopMode.all);
      current.value = entries.first;
      unawaited(player.play());
    } catch (_) {
      error.value = 'تعذّر بدء تلاوة الحفظ. تحقق من الاتصال بالإنترنت أو حمّل السورة أولًا.';
    }
  }

  Future<void> toggle() async {
    _pauseTimer?.cancel();
    if (player.playing) {
      await player.pause();
    } else {
      unawaited(player.play());
    }
  }

  Future<void> next() => player.seekToNext();
  Future<void> previous() => player.seekToPrevious();

  Future<void> stop() async {
    _sleep?.cancel();
    _pauseTimer?.cancel();
    _hifzPauseSeconds = 0;
    _playingReciterName = null;
    _sleepMinutes = null;
    sleepAt.value = null;
    current.value = null;
    await player.stop();
  }

  Future<void> restartHere() async {
    final c = current.value;
    if (c == null) return;
    await play(c.$1, from: c.$2 < 1 ? 1 : c.$2);
  }

  Future<void> setSpeed(double v) async {
    await prefs.setDouble('au_speed', v);
    await player.setSpeed(v);
  }

  Future<void> setLoop(bool v) async {
    await prefs.setBool('au_loop', v);
    final isFull = current.value?.$2 == -1;
    await player.setLoopMode(v ? (isFull ? LoopMode.one : LoopMode.all) : LoopMode.off);
  }

  void setSleep(Duration? d) {
    _sleep?.cancel();
    _sleepMinutes = d?.inMinutes;
    sleepAt.value = null;
    if (d == null) return;
    sleepAt.value = DateTime.now().add(d);
    _sleep = Timer(d, () {
      unawaited(player.pause());
      _sleepMinutes = null;
      sleepAt.value = null;
    });
  }

  // ----- التحميل للاستماع دون إنترنت -----
  void cancelDownload() => _cancelDownload = true;

  Future<bool> downloadSurah(int surah) async {
    if (download.value != null) return false;
    final root = _root;
    if (root == null) {
      error.value = 'التخزين المحلي غير متاح على هذا الجهاز.';
      return false;
    }

    final sr = activeSurahReciter;
    if (sr != null) {
      if (!sr.hasSurah(surah)) {
        error.value = 'هذه السورة غير متوفرة بصوت ${sr.name}.';
        return false;
      }
      _cancelDownload = false;
      download.value = (surah, 0.0);
      final dir = Directory('${root.path}/sr_${sr.id}');
      final client = http.Client();
      IOSink? sink;
      File? tmp;
      try {
        await dir.create(recursive: true);
        final req = http.Request('GET', Uri.parse(sr.surahUrl(surah)));
        final streamed = await client.send(req).timeout(const Duration(seconds: 30));
        if (streamed.statusCode != 200) throw HttpException('HTTP ${streamed.statusCode}');
        final total = streamed.contentLength ?? 0;
        final f = _surahFile(sr, surah)!;
        final partFile = File('${f.path}.part');
        tmp = partFile;
        final out = partFile.openWrite();
        sink = out;
        var received = 0;
        await for (final chunk in streamed.stream) {
          if (_cancelDownload) {
            await out.close();
            sink = null;
            if (partFile.existsSync()) await partFile.delete();
            tmp = null;
            return false;
          }
          out.add(chunk);
          received += chunk.length;
          if (total > 0) download.value = (surah, (received / total).clamp(0.0, 1.0));
        }
        await out.flush();
        await out.close();
        sink = null;
        await partFile.rename(f.path);
        tmp = null;
        return true;
      } catch (_) {
        try {
          await sink?.close();
        } catch (_) {}
        try {
          if (tmp != null && tmp.existsSync()) await tmp.delete();
        } catch (_) {}
        error.value = 'تعذّر تحميل السورة. تحقق من الاتصال وأعد المحاولة.';
        return false;
      } finally {
        client.close();
        download.value = null;
        filesTick.value++;
      }
    }

    final r = currentReciter;
    final count = quran.getVerseCount(surah);
    final todo = <(int, int)>[
      if (surah != 1 && surah != 9) (1, 1),
      for (var a = 1; a <= count; a++) (surah, a),
    ].where((e) => !_hasLocal(r, e.$1, e.$2)).toList();

    _cancelDownload = false;
    var done = 0;
    download.value = (surah, 0.0);
    final dir = Directory('${root.path}/${r.folder}');
    final client = http.Client();
    try {
      await dir.create(recursive: true);
      for (var i = 0; i < todo.length; i += 4) {
        if (_cancelDownload) break;
        final batch = todo.skip(i).take(4).toList();
        await Future.wait(batch.map((e) async {
          final res = await client
              .get(Uri.parse(ayahUrl(r, e.$1, e.$2)))
              .timeout(const Duration(seconds: 30));
          if (res.statusCode != 200 || res.bodyBytes.length < 1000) {
            throw HttpException('HTTP ${res.statusCode}');
          }
          final f = File('${dir.path}/${ayahFileName(e.$1, e.$2)}');
          final tmp = File('${f.path}.part');
          await tmp.writeAsBytes(res.bodyBytes, flush: true);
          await tmp.rename(f.path);
          done++;
          download.value = (surah, done / todo.length);
        }));
      }
      return !_cancelDownload;
    } catch (_) {
      error.value = 'تعذّر تحميل السورة. تحقق من الاتصال وأعد المحاولة.';
      return false;
    } finally {
      client.close();
      download.value = null;
      filesTick.value++;
    }
  }

  Future<void> deleteSurah(int surah) async {
    final sr = activeSurahReciter;
    if (sr != null) {
      try {
        final f = _surahFile(sr, surah);
        if (f != null && f.existsSync()) await f.delete();
      } catch (_) {}
      filesTick.value++;
      return;
    }
    final r = currentReciter;
    for (var a = 1; a <= quran.getVerseCount(surah); a++) {
      try {
        final f = _file(r, surah, a);
        if (f != null && f.existsSync()) await f.delete();
      } catch (_) {}
    }
    filesTick.value++;
  }
}

// ---------- واجهة اختيار القارئ (آية بآية + أكثر من ٢٥٠ قارئًا سورة كاملة) ----------
Future<void> pickReciter(BuildContext context) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => _ReciterPickerSheet(
      onChanged: () => changed = true,
    ),
  );
  if (changed) {
    final au = QuranAudio.I;
    if (au.current.value != null) await au.restartHere();
  }
}

class _ReciterPickerSheet extends StatefulWidget {
  const _ReciterPickerSheet({required this.onChanged});
  final VoidCallback onChanged;

  @override
  State<_ReciterPickerSheet> createState() => _ReciterPickerSheetState();
}

class _ReciterPickerSheetState extends State<_ReciterPickerSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: isSurahReciterActive ? 1 : 0);
  final _searchCtrl = TextEditingController();
  String _query = '';
  List<SurahReciter> _dir = const [];
  bool _loadingDir = false;

  static const _quickNames = <String>[
    'إسلام صبحي',
    'هزاع البلوشي',
    'ياسر الدوسري',
    'إدريس أبكر',
    'خالد الجليل',
    'بندر بليلة',
    'وديع اليمني',
    'رعد',
    'منصور السالمي',
    'ماهر المعيقلي',
    'مشاري',
    'ناصر القطامي',
    'فارس عباد',
    'عبدالباسط',
    'عبدالرحمن مسعد',
    'شريف مصطفى',
  ];

  @override
  void initState() {
    super.initState();
    _loadDir();
  }

  Future<void> _loadDir({bool force = false}) async {
    setState(() => _loadingDir = true);
    final list = await Mp3QuranDirectory.fetch(forceRefresh: force);
    if (mounted) {
      setState(() {
        _dir = list;
        _loadingDir = false;
      });
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeSr = activeSurahReciter;
    final qNorm = _normReciter(_query);

    final filteredAyah = [
      for (var i = 0; i < kReciters.length; i++)
        if (qNorm.isEmpty || _normReciter(kReciters[i].name).contains(qNorm)) (i, kReciters[i]),
    ];

    final filteredSurah = [
      for (final r in _dir)
        if (qNorm.isEmpty || _normReciter(r.name).contains(qNorm)) r,
    ];

    final availableQuick = [
      for (final qn in _quickNames)
        if (_dir.any((r) => _normReciter(r.name).contains(_normReciter(qn)))) qn,
    ];

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .82,
        child: Column(
          children: [
            const Text('اختر القارئ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'ابحث عن قارئ (مثلاً: إسلام، هزاع، ياسر، إدريس)...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 6),
            TabBar(
              controller: _tabs,
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
              indicatorColor: kGreen,
              tabs: [
                Tab(text: 'آية بآية للحفظ (${arabicNumber(kReciters.length)})'),
                Tab(text: 'تلاوات خاشعة (${arabicNumber(_dir.length)}+)'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  // تبويب قرّاء الآية بآية
                  ListView.builder(
                    itemCount: filteredAyah.length,
                    itemBuilder: (_, idx) {
                      final (origIdx, r) = filteredAyah[idx];
                      final selected = !isSurahReciterActive && origIdx == reciterIdx;
                      return ListTile(
                        leading: Icon(Icons.record_voice_over, color: selected ? kGold : null),
                        title: Text(r.name, style: TextStyle(fontWeight: selected ? FontWeight.bold : null)),
                        subtitle: Text('${r.tag} • تتبع الآية وتكرارها للحفظ'),
                        trailing: selected ? const Icon(Icons.check_circle, color: kGreen) : null,
                        onTap: () async {
                          await selectAyahReciter(origIdx);
                          widget.onChanged();
                          if (context.mounted) Navigator.pop(context);
                        },
                      );
                    },
                  ),
                  // تبويب قرّاء السورة الكاملة (mp3quran.net)
                  Column(
                    children: [
                      if (availableQuick.isNotEmpty)
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            children: [
                              for (final qn in availableQuick)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: ActionChip(
                                  label: Text(qn, style: const TextStyle(fontSize: 12)),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    _searchCtrl.text = qn;
                                    setState(() => _query = qn);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _loadingDir
                            ? const Center(child: CircularProgressIndicator())
                            : _dir.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.cloud_off, size: 40),
                                          const SizedBox(height: 8),
                                          const Text(
                                            'اتصل بالإنترنت مرة واحدة لتحميل دليل أكثر من ٢٥٠ قارئًا',
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 10),
                                          FilledButton.icon(
                                            onPressed: () => _loadDir(force: true),
                                            icon: const Icon(Icons.refresh),
                                            label: const Text('تحديث القائمة'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : filteredSurah.isEmpty
                                    ? const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(20),
                                          child: Text(
                                            'لم يُعثر على القارئ بهذا الاسم في دليل المكتبة الصوتية. جرّب كتابة الاسم الأول فقط أو اختر من القراء المقترحين.',
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      )
                                    : ListView.builder(
                                        itemCount: filteredSurah.length,
                                        itemBuilder: (_, idx) {
                                          final r = filteredSurah[idx];
                                          final selected = activeSr?.id == r.id;
                                          final sCount = r.surahs.isEmpty ? 114 : r.surahs.length;
                                          return ListTile(
                                            leading: Icon(Icons.graphic_eq, color: selected ? kGold : null),
                                            title: Text(r.name,
                                                style: TextStyle(fontWeight: selected ? FontWeight.bold : null)),
                                            subtitle: Text('${r.moshafName} • ${arabicNumber(sCount)} سورة'),
                                            trailing: selected ? const Icon(Icons.check_circle, color: kGreen) : null,
                                            onTap: () async {
                                              await selectSurahReciter(r);
                                              widget.onChanged();
                                              if (context.mounted) Navigator.pop(context);
                                            },
                                          );
                                        },
                                      ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAudioOptions(BuildContext context, int surah) {
  final au = QuranAudio.I;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheetCtx, setSheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ListenableBuilder(
            listenable: Listenable.merge([au.download, au.sleepAt, au.filesTick]),
            builder: (_, __) {
              final dl = au.download.value;
              final double? progress = (dl != null && dl.$1 == surah) ? dl.$2 : null;
              final downloaded = progress == null && au.isDownloaded(surah);
              final sleepAt = au.sleepAt.value;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('خيارات التلاوة',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.record_voice_over),
                    title: const Text('القارئ'),
                    subtitle: Text(currentReciterDisplayName),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      await pickReciter(sheetCtx);
                      setSheet(() {});
                    },
                  ),
                  if (!isSurahReciterActive) ...[
                    const Text('تكرار كل آية', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    SegmentedButton<int>(
                      segments: [
                        for (final n in const [1, 2, 3, 5, 10])
                          ButtonSegment(value: n, label: Text(arabicNumber(n))),
                      ],
                      selected: {const [1, 2, 3, 5, 10].contains(au.repeatEach) ? au.repeatEach : 1},
                      onSelectionChanged: (v) async {
                        await prefs.setInt('au_rep', v.first);
                        setSheet(() {});
                        if (au.current.value != null) await au.restartHere();
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Text('سرعة التلاوة', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  SegmentedButton<double>(
                    segments: const [
                      ButtonSegment(value: 0.75, label: Text('٠٫٧٥×')),
                      ButtonSegment(value: 1.0, label: Text('١×')),
                      ButtonSegment(value: 1.25, label: Text('١٫٢٥×')),
                      ButtonSegment(value: 1.5, label: Text('١٫٥×')),
                    ],
                    selected: {const [0.75, 1.0, 1.25, 1.5].contains(au.speed) ? au.speed : 1.0},
                    onSelectionChanged: (v) async {
                      await au.setSpeed(v.first);
                      setSheet(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إعادة السورة بعد انتهائها'),
                    value: au.loopSurah,
                    onChanged: (v) async {
                      await au.setLoop(v);
                      setSheet(() {});
                    },
                  ),
                  const Text('مؤقّت النوم', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('إيقاف'),
                        selected: sleepAt == null,
                        onSelected: (_) => au.setSleep(null),
                      ),
                      for (final m in const [15, 30, 60])
                        ChoiceChip(
                          label: Text('${arabicNumber(m)} د'),
                          selected: au.sleepMinutes == m,
                          onSelected: (_) => au.setSleep(Duration(minutes: m)),
                        ),
                    ],
                  ),
                  if (sleepAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('سيتوقف التشغيل عند ${formatTimeAr(sleepAt)}',
                          style: const TextStyle(fontSize: 12)),
                    ),
                  const Divider(height: 24),
                  if (progress != null) ...[
                    Text('جارٍ تحميل السورة... ${arabicNumber((progress * 100).round())}٪'),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: progress),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(onPressed: au.cancelDownload, child: const Text('إلغاء')),
                    ),
                  ] else if (downloaded)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.download_done, color: kGreen),
                      title: const Text('السورة محمّلة للاستماع دون إنترنت'),
                      subtitle: const Text('اضغط لحذف الملفات الصوتية'),
                      onTap: () => au.deleteSurah(surah),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.download),
                      title: const Text('تحميل السورة للاستماع دون إنترنت'),
                      subtitle: Text('بصوت $currentReciterDisplayName'),
                      onTap: () async {
                        final ok = await au.downloadSurah(surah);
                        if (ok && context.mounted) toast(context, 'تم تحميل السورة');
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// شريط التحكم أسفل شاشة القراءة (يظهر عند تشغيل تلاوة هذه السورة).
class AudioBar extends StatelessWidget {
  const AudioBar({super.key, required this.surah});
  final int surah;

  String _fmtDur(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${arabicNumber(m)}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final au = QuranAudio.I;
    return ValueListenableBuilder<(int, int)?>(
      valueListenable: au.current,
      builder: (context, cur, _) {
        if (cur == null || cur.$1 != surah) return const SizedBox.shrink();
        final isFullSurah = cur.$2 == -1;
        final label = isFullSurah
            ? 'تلاوة السورة كاملة'
            : (cur.$2 == 0 ? 'البسملة' : 'الآية ${arabicNumber(cur.$2)}');
        return Material(
          color: kDeep,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isFullSurah)
                    StreamBuilder<Duration>(
                      stream: au.player.positionStream,
                      builder: (_, snap) {
                        final pos = snap.data ?? Duration.zero;
                        final dur = au.player.duration ?? Duration.zero;
                        final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                        return Row(
                          children: [
                            const SizedBox(width: 8),
                            Text(_fmtDur(pos), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2.5,
                                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                ),
                                child: Slider(
                                  activeColor: kGold,
                                  inactiveColor: Colors.white24,
                                  value: pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble(),
                                  max: maxMs,
                                  onChanged: (v) => au.player.seek(Duration(milliseconds: v.round())),
                                ),
                              ),
                            ),
                            Text(_fmtDur(dur), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(width: 8),
                          ],
                        );
                      },
                    ),
                  Row(
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isFullSurah)
                              IconButton(
                                color: Colors.white,
                                tooltip: 'السابق',
                                icon: const Icon(Icons.skip_previous),
                                onPressed: au.previous,
                              ),
                            const _PlayPauseButton(),
                            if (!isFullSurah)
                              IconButton(
                                color: Colors.white,
                                tooltip: 'التالي',
                                icon: const Icon(Icons.skip_next),
                                onPressed: au.next,
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(label,
                                style: const TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 14)),
                            Text(au.playingReciterName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                      IconButton(
                        color: Colors.white,
                        tooltip: 'خيارات التلاوة',
                        icon: const Icon(Icons.tune),
                        onPressed: () => showAudioOptions(context, surah),
                      ),
                      IconButton(
                        color: Colors.white,
                        tooltip: 'إيقاف',
                        icon: const Icon(Icons.stop_circle_outlined),
                        onPressed: au.stop,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton();

  @override
  Widget build(BuildContext context) {
    final p = QuranAudio.I.player;
    return StreamBuilder<PlayerState>(
      stream: p.playerStateStream,
      initialData: p.playerState,
      builder: (_, snap) {
        final st = snap.data;
        final loading = st != null &&
            st.playing &&
            (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering);
        if (loading) {
          return const SizedBox(
            width: 48,
            height: 48,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2.5, color: kGold),
            ),
          );
        }
        final playing = st?.playing ?? false;
        return IconButton(
          color: kGold,
          iconSize: 36,
          tooltip: playing ? 'إيقاف مؤقت' : 'تشغيل',
          icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_filled),
          onPressed: QuranAudio.I.toggle,
        );
      },
    );
  }
}

/// مشغّل مصغّر يظهر في الشاشة الرئيسية أثناء التلاوة.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final au = QuranAudio.I;
    return ValueListenableBuilder<(int, int)?>(
      valueListenable: au.current,
      builder: (context, cur, _) {
        if (cur == null) return const SizedBox.shrink();
        final label = cur.$2 == -1
            ? au.playingReciterName
            : (cur.$2 == 0 ? 'البسملة' : 'الآية ${arabicNumber(cur.$2)}');
        return Material(
          color: kDeep,
          child: InkWell(
            onTap: () => openSurah(context, cur.$1, cur.$2 < 1 ? 1 : cur.$2),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.graphic_eq, color: kGold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'سورة ${quran.getSurahNameArabic(cur.$1)} • $label',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Directionality(textDirection: TextDirection.ltr, child: _PlayPauseButton()),
                  IconButton(
                    color: Colors.white70,
                    tooltip: 'إيقاف',
                    icon: const Icon(Icons.close),
                    onPressed: au.stop,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
