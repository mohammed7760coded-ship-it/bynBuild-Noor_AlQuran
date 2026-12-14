import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'quran_page.dart';

class TafsirSource {
  const TafsirSource(this.name, this.id);
  final String name;
  final int id; // معرّف المورد في Quran.com API v4
}

const kTafsirs = <TafsirSource>[
  TafsirSource('التفسير الميسّر', 16),
  TafsirSource('تفسير السعدي', 91),
  TafsirSource('تفسير ابن كثير', 14),
  TafsirSource('تفسير الطبري', 15),
];

String _clean(String html) {
  final t = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
  return t.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// يعيد (نص التفسير، اسم المصدر). يُخزَّن محليًا بعد أول جلب فيعمل دون إنترنت لاحقًا.
Future<(String, String)> fetchTafsir(TafsirSource src, int s, int a) async {
  final key = '$s:$a';
  File? cache;
  try {
    final docs = await getApplicationDocumentsDirectory();
    cache = File('${docs.path}/tafsir/${src.id}/${s}_$a.json');
    if (await cache.exists()) {
      final m = jsonDecode(await cache.readAsString()) as Map<String, dynamic>;
      return (m['text'] as String, m['name'] as String);
    }
  } catch (_) {}

  final res = await http
      .get(
        Uri.parse('https://api.quran.com/api/v4/tafsirs/${src.id}/by_ayah/$key'),
        headers: const {'Accept': 'application/json'},
      )
      .timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');

  final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  String? raw;
  String? name;

  final t = j['tafsir'];
  if (t is Map) {
    final verses = t['verses'];
    if (verses is Map && verses[key] is Map) {
      final v = verses[key] as Map;
      if (v['text'] is String) raw = v['text'] as String;
      if (v['resource_name'] is String) name = v['resource_name'] as String;
    }
    if (raw == null && t['text'] is String) raw = t['text'] as String;
    if (name == null && t['resource_name'] is String) name = t['resource_name'] as String;
  }
  final list = j['tafsirs'];
  if (raw == null && list is List && list.isNotEmpty && list.first is Map) {
    final v = list.first as Map;
    if (v['text'] is String) raw = v['text'] as String;
    if (v['resource_name'] is String) name = v['resource_name'] as String;
  }
  if (raw == null || raw.trim().isEmpty) throw const FormatException('empty');

  final text = _clean(raw);
  final shownName = name ?? src.name;
  try {
    if (cache != null) {
      await cache.parent.create(recursive: true);
      await cache.writeAsString(jsonEncode({'text': text, 'name': shownName}));
    }
  } catch (_) {}
  return (text, shownName);
}

Future<void> showTafsir(BuildContext context, int s, int a) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TafsirSheet(surah: s, ayah: a),
    );

class _TafsirSheet extends StatefulWidget {
  const _TafsirSheet({required this.surah, required this.ayah});
  final int surah;
  final int ayah;

  @override
  State<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<_TafsirSheet> {
  int _src = (prefs.getInt('tafsir') ?? 0).clamp(0, kTafsirs.length - 1);
  late Future<(String, String)> _future = fetchTafsir(kTafsirs[_src], widget.surah, widget.ayah);

  void _reload() => setState(() => _future = fetchTafsir(kTafsirs[_src], widget.surah, widget.ayah));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .82,
        child: Column(
          children: [
            Text(
              'سورة ${quran.getSurahNameArabic(widget.surah)} - الآية ${arabicNumber(widget.ayah)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 140),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kGold.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      cleanVerse(widget.surah, widget.ayah),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: kQuranFont, fontSize: 22, height: 1.9),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (var i = 0; i < kTafsirs.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(kTafsirs[i].name),
                        selected: _src == i,
                        onSelected: (_) {
                          _src = i;
                          prefs.setInt('tafsir', i);
                          _reload();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: FutureBuilder<(String, String)>(
                future: _future,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off, size: 40),
                            const SizedBox(height: 10),
                            const Text(
                              'تعذّر جلب التفسير. يلزم اتصال بالإنترنت أول مرة، ثم يُحفظ للاستخدام دون إنترنت.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: _reload,
                              icon: const Icon(Icons.refresh),
                              label: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final (text, name) = snap.data!;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SelectableText(text, style: const TextStyle(fontSize: 18, height: 1.95)),
                        const SizedBox(height: 14),
                        Text('المصدر: $name عبر Quran.com',
                            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
