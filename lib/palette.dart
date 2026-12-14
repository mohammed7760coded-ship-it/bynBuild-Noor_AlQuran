import 'package:flutter/material.dart';

import 'main.dart';

/// ثيم ألوان كامل: deep (الخلفيات الداكنة وشريط العنوان)، green (اللون الأساسي)، gold (لون التمييز).
class NoorPalette {
  const NoorPalette(this.id, this.name, this.deep, this.green, this.gold, {this.amoled = false});

  final String id;
  final String name;
  final Color deep;
  final Color green;
  final Color gold;

  /// في الوضع الداكن تصبح الخلفيات سوداء تمامًا (توفير بطارية على شاشات AMOLED).
  final bool amoled;
}

const kPalettes = <NoorPalette>[
  NoorPalette('emerald', 'الزمردي', Color(0xFF06251F), Color(0xFF0F5C4C), Color(0xFFE8C66A)),
  NoorPalette('royal', 'الأزرق الملكي', Color(0xFF0B1F3A), Color(0xFF1D4E89), Color(0xFFF2C14E)),
  NoorPalette('turquoise', 'الفيروزي', Color(0xFF062B33), Color(0xFF0E7C86), Color(0xFFF6D365)),
  NoorPalette('burgundy', 'العنابي', Color(0xFF2B0A14), Color(0xFF7A1F3D), Color(0xFFE6C27A)),
  NoorPalette('violet', 'البنفسجي', Color(0xFF1E1033), Color(0xFF5B3A8E), Color(0xFFE9C46A)),
  NoorPalette('desert', 'الرمل', Color(0xFF2B1B0E), Color(0xFF8A5A2B), Color(0xFFF0D29A)),
  NoorPalette('rose', 'الوردي', Color(0xFF3A1230), Color(0xFFB0457F), Color(0xFFFFD7A8)),
  NoorPalette('slate', 'الرمادي الفحمي', Color(0xFF14181C), Color(0xFF3B4A57), Color(0xFFC9D6DF)),
  NoorPalette('amoled', 'الأسود (أموليد)', Color(0xFF000000), Color(0xFF1F3A33), Color(0xFFD4AF37), amoled: true),
];

/// ألوان التمييز المتاحة مع اللون المخصص.
const kGoldChoices = <Color>[
  Color(0xFFE8C66A),
  Color(0xFFF2994A),
  Color(0xFFF5F5F5),
  Color(0xFF7FDBCA),
  Color(0xFFFF8FA3),
];

NoorPalette customPalette(double hue, Color gold) => NoorPalette(
      'custom',
      'مخصص',
      HSLColor.fromAHSL(1, hue, .62, .11).toColor(),
      HSLColor.fromAHSL(1, hue, .55, .27).toColor(),
      gold,
    );

NoorPalette _loadPalette() {
  final id = prefs.getString('palette') ?? 'emerald';
  if (id == 'custom') {
    final hue = (prefs.getDouble('pal_hue') ?? 160.0).clamp(0.0, 360.0).toDouble();
    final gold = Color(prefs.getInt('pal_gold') ?? kGoldChoices.first.toARGB32());
    return customPalette(hue, gold);
  }
  return kPalettes.firstWhere((p) => p.id == id, orElse: () => kPalettes.first);
}

final paletteNotifier = ValueNotifier<NoorPalette>(_loadPalette());

/// يعيد بناء كل عناصر الواجهة الحالية (مع الحفاظ على الصفحات المفتوحة وحالتها)
/// ليأخذ كل عنصر الألوان الجديدة، حتى العناصر التي تقرأ kGreen وأخواتها مباشرة.
void rebuildAllElements() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    void visit(Element e) {
      e.markNeedsBuild();
      if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  });
  WidgetsBinding.instance.scheduleFrame();
}

Future<void> applyPalette(NoorPalette p, {double? hue}) async {
  await prefs.setString('palette', p.id);
  if (p.id == 'custom') {
    await prefs.setDouble('pal_hue', hue ?? 160);
    await prefs.setInt('pal_gold', p.gold.toARGB32());
  }
  paletteNotifier.value = p;
  rebuildAllElements();
}

/// اختيار الثيم في صفحة الإعدادات.
class PaletteSection extends StatelessWidget {
  const PaletteSection({super.key});

  Future<void> _openCustom(BuildContext context) async {
    var hue = (prefs.getDouble('pal_hue') ?? 160.0).clamp(0.0, 360.0).toDouble();
    var gold = Color(prefs.getInt('pal_gold') ?? kGoldChoices.first.toARGB32());
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final preview = customPalette(hue, gold);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('لون مخصص', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Container(
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [preview.green, preview.deep]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: preview.gold, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text('نور القرآن',
                        style: TextStyle(color: preview.gold, fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 14),
                  const Text('اللون الأساسي'),
                  Container(
                    height: 10,
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: LinearGradient(colors: [
                        for (var h = 0; h <= 360; h += 30) HSLColor.fromAHSL(1, h.toDouble(), .6, .4).toColor(),
                      ]),
                    ),
                  ),
                  Slider(
                    value: hue,
                    min: 0,
                    max: 360,
                    onChanged: (v) => setSheet(() => hue = v),
                  ),
                  const Text('لون التمييز'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    children: [
                      for (final g in kGoldChoices)
                        GestureDetector(
                          onTap: () => setSheet(() => gold = g),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: g,
                            child: gold.toARGB32() == g.toARGB32()
                                ? const Icon(Icons.check, color: Colors.black87, size: 20)
                                : null,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      Navigator.pop(sheet);
                      await applyPalette(customPalette(hue, gold), hue: hue);
                    },
                    child: const Text('تطبيق'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NoorPalette>(
        valueListenable: paletteNotifier,
        builder: (_, cur, __) {
          Widget swatch(NoorPalette p, {VoidCallback? onTap, Widget? center}) {
            final sel = cur.id == p.id;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap ?? () => applyPalette(p),
              child: SizedBox(
                width: 74,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [p.green, p.deep],
                        ),
                        border: Border.all(color: sel ? p.gold : Colors.transparent, width: 3),
                        boxShadow: sel ? [BoxShadow(color: p.gold.withValues(alpha: .5), blurRadius: 8)] : null,
                      ),
                      child: center ??
                          (sel
                              ? Icon(Icons.check, color: p.gold)
                              : Align(
                                  alignment: Alignment.bottomLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: CircleAvatar(radius: 6, backgroundColor: p.gold),
                                  ),
                                )),
                    ),
                    const SizedBox(height: 4),
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
                  ],
                ),
              ),
            );
          }

          final custom = customPalette((prefs.getDouble('pal_hue') ?? 160.0).clamp(0.0, 360.0).toDouble(),
              Color(prefs.getInt('pal_gold') ?? kGoldChoices.first.toARGB32()));
          return Wrap(
            spacing: 6,
            runSpacing: 10,
            children: [
              for (final p in kPalettes) swatch(p),
              swatch(
                cur.id == 'custom' ? cur : custom,
                onTap: () => _openCustom(context),
                center: cur.id == 'custom' ? null : const Icon(Icons.palette, color: Colors.white),
              ),
            ],
          );
        },
      );
}
