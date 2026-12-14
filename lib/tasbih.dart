import 'dart:math';

import 'package:flutter/material.dart';

import 'main.dart';
import 'quran_page.dart';

const _defaultPhrases = [
  'سُبْحَانَ اللَّهِ',
  'الْحَمْدُ لِلَّهِ',
  'اللَّهُ أَكْبَرُ',
  'لَا إِلَهَ إِلَّا اللَّهُ',
  'أَسْتَغْفِرُ اللَّهَ',
  'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ',
  'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
  'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
];

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  int _selected = 0;
  int _target = prefs.getInt('target') ?? 33;

  List<String> get _custom => prefs.getStringList('customTasbih') ?? [];
  List<String> get _allPhrases => [..._defaultPhrases, ..._custom];

  int get _count => prefs.getInt('count$_selected') ?? 0;
  int get _total => prefs.getInt('total') ?? 0;

  String get _todayKey {
    final n = DateTime.now();
    return 'tasbih_day_${n.year}_${n.month}_${n.day}';
  }

  int get _todayCount => prefs.getInt(_todayKey) ?? 0;

  void _increment() {
    final next = _count + 1;
    setState(() {
      prefs.setInt('count$_selected', next);
      prefs.setInt('total', _total + 1);
      prefs.setInt(_todayKey, _todayCount + 1);
    });
    haptic(strong: next % _target == 0);
  }

  Future<void> _addCustomPhrase() async {
    final c = TextEditingController();
    final phrase = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('إضافة ذكر مخصص'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'مثال: سُبْحَانَ اللَّهِ الْعَظِيمِ',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('إضافة')),
        ],
      ),
    );
    c.dispose();
    final trimmed = (phrase ?? '').trim();
    if (trimmed.isEmpty) return;
    final list = [..._custom, trimmed];
    await prefs.setStringList('customTasbih', list);
    if (mounted) {
      setState(() => _selected = _defaultPhrases.length + list.length - 1);
      toast(context, 'تمت إضافة الذكر');
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تصفير العداد'),
        content: const Text('هل تريد تصفير عداد هذا الذكر؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تصفير')),
        ],
      ),
    );
    if (ok != true) return;
    await prefs.setInt('count$_selected', 0);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final phrases = _allPhrases;
    if (_selected >= phrases.length) _selected = 0;
    final inRound = _count == 0 ? 0 : (_count - 1) % _target + 1;
    final size = min(MediaQuery.sizeOf(context).shortestSide * .62, 290.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('المسبحة الإلكترونية'),
        actions: [
          IconButton(tooltip: 'إضافة ذكر مخصص', onPressed: _addCustomPhrase, icon: const Icon(Icons.add_circle_outline)),
          IconButton(tooltip: 'تصفير العداد', onPressed: _reset, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Centered(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < phrases.length; i++)
                    ChoiceChip(
                      label: Text(phrases[i]),
                      selected: _selected == i,
                      onSelected: (_) => setState(() => _selected = i),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SegmentedButton<int>(
                segments: [
                  for (final t in [33, 100, 1000])
                    ButtonSegment(value: t, label: Text(arabicNumber(t))),
                ],
                selected: {_target},
                onSelectionChanged: (v) {
                  setState(() => _target = v.first);
                  prefs.setInt('target', _target);
                },
              ),
              const SizedBox(height: 20),
              Text(phrases[_selected],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              SizedBox.square(
                dimension: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: inRound / _target,
                      strokeWidth: 10,
                      color: kGold,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Material(
                        color: kGreen,
                        shape: const CircleBorder(),
                        elevation: 8,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _increment,
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: FittedBox(
                              child: Text(arabicNumber(_count),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(children: [
                    Text(arabicNumber(_count ~/ _target),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const Text('الدورات', style: TextStyle(fontSize: 12)),
                  ]),
                  Column(children: [
                    Text(arabicNumber(_todayCount),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: scheme.primary)),
                    const Text('تسبيح اليوم', style: TextStyle(fontSize: 12)),
                  ]),
                  Column(children: [
                    Text(arabicNumber(_total),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const Text('المجموع الكلي', style: TextStyle(fontSize: 12)),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
