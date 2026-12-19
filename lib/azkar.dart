import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;

import 'main.dart';
import 'names.dart';
import 'quran_page.dart';

class ZikrItem {
  const ZikrItem({
    required this.id,
    required this.text,
    this.count = 1,
    this.virtue = '',
    this.source = '',
  });
  final String id;
  final String text;
  final int count;
  final String virtue;
  final String source;
}

class ZikrSection {
  const ZikrSection(this.title, this.icon, this.items);
  final String title;
  final IconData icon;
  final List<ZikrItem> items;
}

String _verses(int surah, int from, int to) =>
    [for (var i = from; i <= to; i++) cleanVerse(surah, i)].join(' ۝ ');

String _surah(int s) => '${quran.basmala}\n${_verses(s, 1, quran.getVerseCount(s))}';

List<ZikrSection> buildAzkarSections() {
  final kursi = _verses(2, 255, 255);
  final baqarahEnd = _verses(2, 285, 286);
  final fatiha = _verses(1, 1, 7);
  final ikhlas = _surah(112);
  final falaq = _surah(113);
  final nas = _surah(114);

  return [
    ZikrSection('أذكار الصباح', Icons.wb_sunny, [
      ZikrItem(id: 'm1', text: kursi, count: 1, virtue: 'حفظ من الله حتى المساء', source: 'سورة البقرة ٢٥٥'),
      ZikrItem(id: 'm2', text: ikhlas, count: 3, virtue: 'تكفي العبد مع المعوذتين من كل شيء', source: 'سورة الإخلاص'),
      ZikrItem(id: 'm3', text: falaq, count: 3, virtue: 'تحصين من شر المخلوقات والحسد', source: 'سورة الفلق'),
      ZikrItem(id: 'm4', text: nas, count: 3, virtue: 'تحصين من الوسواس والشرور', source: 'سورة الناس'),
      const ZikrItem(
        id: 'm5',
        text: 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
        count: 1,
        virtue: 'استفتاح اليوم بالتوحيد والحمد',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'm6',
        text: 'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ',
        count: 1,
        virtue: 'تفويض الأمر كله لله في الصباح',
        source: 'السنن',
      ),
      const ZikrItem(
        id: 'm7',
        text: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
        count: 1,
        virtue: 'سيد الاستغفار؛ من قاله موقنًا به كان من أهل الجنة',
        source: 'صحيح البخاري',
      ),
      const ZikrItem(
        id: 'm8',
        text: 'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
        count: 3,
        virtue: 'وقاية من البلاء المفاجئ حتى المساء',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(
        id: 'm9',
        text: 'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا',
        count: 3,
        virtue: 'من قالها حين يصبح وحين يمسي كان حقًا على الله أن يرضيه',
        source: 'أحمد والترمذي',
      ),
      const ZikrItem(
        id: 'm10',
        text: 'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ، وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ',
        count: 1,
        virtue: 'طلب العون وصلاح الأحوال كلها',
        source: 'النسائي والحاكم',
      ),
      const ZikrItem(
        id: 'm11',
        text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا',
        count: 1,
        virtue: 'دعاء جامع لخير الدنيا والآخرة بعد الفجر',
        source: 'ابن ماجه',
      ),
      const ZikrItem(
        id: 'm12',
        text: 'حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ',
        count: 7,
        virtue: 'يكفي الله بها العبد ما أهمّه',
        source: 'أبو داود',
      ),
      const ZikrItem(
        id: 'm13',
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        count: 100,
        virtue: 'تُحطّ بها الخطايا ويُكتب بها أجر عظيم',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('أذكار المساء', Icons.nights_stay, [
      ZikrItem(id: 'e1', text: kursi, count: 1, virtue: 'حفظ من الله حتى الصباح', source: 'سورة البقرة ٢٥٥'),
      ZikrItem(id: 'e2', text: ikhlas, count: 3, virtue: 'تحصين المساء', source: 'سورة الإخلاص'),
      ZikrItem(id: 'e3', text: falaq, count: 3, virtue: 'تحصين من الشرور', source: 'سورة الفلق'),
      ZikrItem(id: 'e4', text: nas, count: 3, virtue: 'تحصين من الوسواس', source: 'سورة الناس'),
      const ZikrItem(
        id: 'e5',
        text: 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
        count: 1,
        virtue: 'استفتاح المساء بذكر الله وحمده',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'e6',
        text: 'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ',
        count: 1,
        virtue: 'تجديد التوكل في المساء',
        source: 'السنن',
      ),
      const ZikrItem(
        id: 'e7',
        text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
        count: 3,
        virtue: 'حماية وحرز في الليل',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'e8',
        text: 'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
        count: 3,
        virtue: 'حفظ من كل ضرر حتى الصباح',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(
        id: 'e9',
        text: 'اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَهَ إِلَّا أَنْتَ',
        count: 3,
        virtue: 'سؤال الله العافية في الجسد والحواس',
        source: 'أبو داود',
      ),
      const ZikrItem(
        id: 'e10',
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        count: 100,
        virtue: 'فضل عظيم ومغفرة للذنوب',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('أذكار بعد الصلاة', Icons.mosque, [
      const ZikrItem(id: 'p1', text: 'أَسْتَغْفِرُ اللَّهَ', count: 3, virtue: 'يُقال فور السلام من الصلاة', source: 'صحيح مسلم'),
      const ZikrItem(
        id: 'p2',
        text: 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ',
        count: 1,
        virtue: 'من هدي النبي ﷺ بعد كل فريضة',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(id: 'p3', text: 'سُبْحَانَ اللَّهِ', count: 33, virtue: 'تُغفر بها الخطايا بعد الصلاة', source: 'صحيح مسلم'),
      const ZikrItem(id: 'p4', text: 'الْحَمْدُ لِلَّهِ', count: 33, virtue: 'تمام التسبيح والتحميد', source: 'صحيح مسلم'),
      const ZikrItem(id: 'p5', text: 'اللَّهُ أَكْبَرُ', count: 33, virtue: 'تعظيم الله عقب الفريضة', source: 'صحيح مسلم'),
      const ZikrItem(
        id: 'p6',
        text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
        count: 1,
        virtue: 'تمام المئة بعد التسبيح',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'p7',
        text: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ',
        count: 1,
        virtue: 'وصية نبوية عظيمة دبر كل صلاة',
        source: 'أبو داود والنسائي',
      ),
      ZikrItem(id: 'p8', text: kursi, count: 1, virtue: 'من قرأها دبر كل صلاة لم يمنعه من دخول الجنة إلا الموت', source: 'النسائي'),
    ]),
    ZikrSection('أذكار النوم', Icons.bedtime, [
      ZikrItem(id: 's1', text: kursi, count: 1, virtue: 'لا يزال على قارئها حافظ من الله حتى يصبح', source: 'صحيح البخاري'),
      ZikrItem(id: 's2', text: baqarahEnd, count: 1, virtue: 'من قرأ الآيتين في ليلة كفتاه', source: 'متفق عليه'),
      ZikrItem(id: 's3', text: ikhlas, count: 3, virtue: 'النفث في الكفين والمسح بهما على الجسد', source: 'صحيح البخاري'),
      ZikrItem(id: 's4', text: falaq, count: 3, virtue: 'حفظ وطمأنينة عند المنام', source: 'صحيح البخاري'),
      ZikrItem(id: 's5', text: nas, count: 3, virtue: 'وقاية في النوم', source: 'صحيح البخاري'),
      const ZikrItem(id: 's6', text: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا', count: 1, virtue: 'ذكر وضع الجنب للنوم', source: 'صحيح البخاري'),
      const ZikrItem(
        id: 's7',
        text: 'اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ',
        count: 3,
        virtue: 'يُقال عند وضع اليد اليمنى تحت الخد',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(id: 's8', text: 'سُبْحَانَ اللَّهِ', count: 33, virtue: 'تسبيح فاطمة رضي الله عنها', source: 'متفق عليه'),
      const ZikrItem(id: 's9', text: 'الْحَمْدُ لِلَّهِ', count: 33, virtue: 'خير من خادم ويعين على النشاط', source: 'متفق عليه'),
      const ZikrItem(id: 's10', text: 'اللَّهُ أَكْبَرُ', count: 34, virtue: 'ختام أذكار النوم بالتكبير', source: 'متفق عليه'),
    ]),
    ZikrSection('أذكار الاستيقاظ', Icons.alarm, [
      const ZikrItem(
        id: 'w1',
        text: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
        count: 1,
        virtue: 'أول ما يُقال عند الاستيقاظ من النوم',
        source: 'صحيح البخاري',
      ),
      const ZikrItem(
        id: 'w2',
        text: 'الْحَمْدُ لِلَّهِ الَّذِي عَافَانِي فِي جَسَدِي، وَرَدَّ عَلَيَّ رُوحِي، وَأَذِنَ لِي بِذِكْرِهِ',
        count: 1,
        virtue: 'شكر الله على نعمة العافية وتجدد الحياة',
        source: 'الترمذي',
      ),
      const ZikrItem(
        id: 'w3',
        text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ، اللَّهُمَّ اغْفِرْ لِي',
        count: 1,
        virtue: 'من تعارّ من الليل فقالها ثم دعا استُجيب له',
        source: 'صحيح البخاري',
      ),
    ]),
    ZikrSection('أذكار الوضوء والأذان', Icons.water_drop_outlined, [
      const ZikrItem(id: 'ad1', text: 'بِسْمِ اللَّهِ', count: 1, virtue: 'عند بدء الوضوء', source: 'أبو داود'),
      const ZikrItem(
        id: 'ad2',
        text: 'أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ، اللَّهُمَّ اجْعَلْنِي مِنَ التَّوَّابِينَ وَاجْعَلْنِي مِنَ الْمُتَطَهِّرِينَ',
        count: 1,
        virtue: 'تُفتح لقائلها أبواب الجنة الثمانية بعد الوضوء',
        source: 'مسلم والترمذي',
      ),
      const ZikrItem(
        id: 'ad3',
        text: 'اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ',
        count: 1,
        virtue: 'تحلّ لقائلها شفاعة النبي ﷺ يوم القيامة بعد الأذان',
        source: 'صحيح البخاري',
      ),
    ]),
    ZikrSection('أذكار المسجد', Icons.account_balance, [
      const ZikrItem(
        id: 'ms1',
        text: 'بِسْمِ اللَّهِ وَالصَّلَاةُ وَالسَّلَامُ عَلَى رَسُولِ اللَّهِ، اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
        count: 1,
        virtue: 'يُقال عند دخول المسجد بالقدم اليمنى',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'ms2',
        text: 'بِسْمِ اللَّهِ وَالصَّلَاةُ وَالسَّلَامُ عَلَى رَسُولِ اللَّهِ، اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
        count: 1,
        virtue: 'يُقال عند الخروج من المسجد بالقدم اليسرى',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'ms3',
        text: 'اللَّهُمَّ اجْعَلْ فِي قَلْبِي نُورًا، وَفِي لِسَانِي نُورًا، وَفِي سَمْعِي نُورًا، وَفِي بَصَرِي نُورًا',
        count: 1,
        virtue: 'دعاء الذهاب إلى المسجد',
        source: 'متفق عليه',
      ),
    ]),
    ZikrSection('أذكار المنزل والخروج', Icons.home_outlined, [
      const ZikrItem(
        id: 'hm1',
        text: 'بِسْمِ اللَّهِ، تَوَكَّلْتُ عَلَى اللَّهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
        count: 1,
        virtue: 'يُقال عند الخروج: هُديت وكُفيت ووُقيت وتنحّى عنك الشيطان',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(
        id: 'hm2',
        text: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ أَنْ أَضِلَّ أَوْ أُضَلَّ، أَوْ أَزِلَّ أَوْ أُزَلَّ، أَوْ أَظْلِمَ أَوْ أُظْلَمَ، أَوْ أَجْهَلَ أَوْ يُجْهَلَ عَلَيَّ',
        count: 1,
        virtue: 'حفظ من الزلل والظلم عند الخروج من البيت',
        source: 'أصحاب السنن',
      ),
      const ZikrItem(
        id: 'hm3',
        text: 'بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى اللَّهِ رَبِّنَا تَوَكَّلْنَا',
        count: 1,
        virtue: 'يُقال عند دخول المنزل ثم يُسلّم على أهله',
        source: 'أبو داود',
      ),
    ]),
    ZikrSection('أذكار السفر والركوب', Icons.flight_takeoff, [
      const ZikrItem(
        id: 'tr1',
        text: 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
        count: 1,
        virtue: 'دعاء ركوب الدابة أو السيارة أو الطائرة',
        source: 'سورة الزخرف ١٣-١٤',
      ),
      const ZikrItem(
        id: 'tr2',
        text: 'اللَّهُمَّ إِنَّا نَسْأَلُكَ فِي سَفَرِنَا هَذَا الْبِرَّ وَالتَّقْوَى، وَمِنَ الْعَمَلِ مَا تَرْضَى، اللَّهُمَّ هَوِّنْ عَلَيْنَا سَفَرَنَا هَذَا وَاطْوِ عَنَّا بُعْدَهُ، اللَّهُمَّ أَنْتَ الصَّاحِبُ فِي السَّفَرِ وَالْخَلِيفَةُ فِي الْأَهْلِ',
        count: 1,
        virtue: 'حفظ المسافر وأهله وتيسير الطريق',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'tr3',
        text: 'آيِبُونَ تَائِبُونَ عَابِدُونَ لِرَبِّنَا حَامِدُونَ',
        count: 1,
        virtue: 'يُقال عند الرجوع من السفر',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('أذكار الطعام والشراب', Icons.restaurant_outlined, [
      const ZikrItem(id: 'fd1', text: 'بِسْمِ اللَّهِ', count: 1, virtue: 'قبل الأكل؛ وإن نسي قال: بسم الله في أوله وآخره', source: 'أبو داود والترمذي'),
      const ZikrItem(
        id: 'fd2',
        text: 'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
        count: 1,
        virtue: 'يُغفر لقائلها ما تقدم من ذنبه بعد الطعام',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(
        id: 'fd3',
        text: 'اللَّهُمَّ بَارِكْ لَهُمْ فِيمَا رَزَقْتَهُمْ، وَاغْفِرْ لَهُمْ وَارْحَمْهُمْ',
        count: 1,
        virtue: 'دعاء الضيف لصاحب الطعام',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('أذكار المطر والرعد والريح', Icons.thunderstorm_outlined, [
      const ZikrItem(id: 'rn1', text: 'اللَّهُمَّ صَيِّبًا نَافِعًا', count: 1, virtue: 'يُقال عند نزول المطر وهو وقت إجابة', source: 'صحيح البخاري'),
      const ZikrItem(id: 'rn2', text: 'مُطِرْنَا بِفَضْلِ اللَّهِ وَرَحْمَتِهِ', count: 1, virtue: 'شكر الله بعد توقف المطر', source: 'متفق عليه'),
      const ZikrItem(
        id: 'rn3',
        text: 'سُبْحَانَ الَّذِي يُسَبِّحُ الرَّعْدُ بِحَمْدِهِ وَالْمَلَائِكَةُ مِنْ خِيفَتِهِ',
        count: 1,
        virtue: 'يُقال عند سماع صوت الرعد',
        source: 'موطأ مالك',
      ),
      const ZikrItem(
        id: 'rn4',
        text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَهَا، وَأَعُوذُ بِكَ مِنْ شَرِّهَا',
        count: 1,
        virtue: 'دعاء هبوب الريح الشديدة',
        source: 'أبو داود',
      ),
    ]),
    ZikrSection('أدعية الهم والكرب والحزن', Icons.favorite_outline, [
      const ZikrItem(
        id: 'kr1',
        text: 'لَا إِلَهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
        count: 3,
        virtue: 'دعوة ذي النون؛ ما دعا بها مسلم في شيء إلا استجاب الله له',
        source: 'الترمذي وأحمد',
      ),
      const ZikrItem(
        id: 'kr2',
        text: 'لَا إِلَهَ إِلَّا اللَّهُ الْعَظِيمُ الْحَلِيمُ، لَا إِلَهَ إِلَّا اللَّهُ رَبُّ الْعَرْشِ الْعَظِيمِ، لَا إِلَهَ إِلَّا اللَّهُ رَبُّ السَّمَاوَاتِ وَرَبُّ الْأَرْضِ وَرَبُّ الْعَرْشِ الْكَرِيمِ',
        count: 1,
        virtue: 'دعاء الكرب الشديد',
        source: 'متفق عليه',
      ),
      const ZikrItem(
        id: 'kr3',
        text: 'اللَّهُمَّ رَحْمَتَكَ أَرْجُو فَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ، وَأَصْلِحْ لِي شَأْنِي كُلَّهُ، لَا إِلَهَ إِلَّا أَنْتَ',
        count: 1,
        virtue: 'دعاء المكروب لتفريج الهم',
        source: 'أبو داود',
      ),
      const ZikrItem(
        id: 'kr4',
        text: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْبُخْلِ وَالْجُبْنِ، وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ',
        count: 1,
        virtue: 'استعاذة جامعة من الهموم والضيق',
        source: 'صحيح البخاري',
      ),
    ]),
    ZikrSection('أدعية الرزق وقضاء الدَّين', Icons.account_balance_wallet_outlined, [
      const ZikrItem(
        id: 'rz1',
        text: 'اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ، وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ',
        count: 3,
        virtue: 'يعين الله بها على سداد الدَّين وسعة الرزق الحلال',
        source: 'الترمذي',
      ),
      const ZikrItem(
        id: 'rz2',
        text: 'رَبِّ إِنِّي لِمَا أَنْزَلْتَ إِلَيَّ مِنْ خَيْرٍ فَقِيرٌ',
        count: 3,
        virtue: 'دعاء موسى عليه السلام عند الشدة والاحتياج',
        source: 'سورة القصص ٢٤',
      ),
      const ZikrItem(
        id: 'rz3',
        text: 'اللَّهُمَّ اغْفِرْ لِي وَارْحَمْنِي وَاهْدِنِي وَعَافِنِي وَارْزُقْنِي',
        count: 1,
        virtue: 'كلمات تجمع لك خير الدنيا والآخرة',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('أدعية الشفاء وعيادة المريض', Icons.healing_outlined, [
      const ZikrItem(
        id: 'sh1',
        text: 'اللَّهُمَّ رَبَّ النَّاسِ أَذْهِبِ الْبَاسَ، اشْفِهِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا',
        count: 3,
        virtue: 'دعاء الشفاء للمريض',
        source: 'متفق عليه',
      ),
      const ZikrItem(
        id: 'sh2',
        text: 'أَسْأَلُ اللَّهَ الْعَظِيمَ رَبَّ الْعَرْشِ الْعَظِيمِ أَنْ يَشْفِيَكَ',
        count: 7,
        virtue: 'من عاد مريضًا فقالها سبعًا عافاه الله ما لم يحضر أجله',
        source: 'أبو داود والترمذي',
      ),
      const ZikrItem(
        id: 'sh3',
        text: 'لَا بَأْسَ طَهُورٌ إِنْ شَاءَ اللَّهُ',
        count: 1,
        virtue: 'تطييب خاطر المريض عند زيارته',
        source: 'صحيح البخاري',
      ),
    ]),
    ZikrSection('دعاء الاستخارة وتيسير الأمور', Icons.alt_route, [
      const ZikrItem(
        id: 'st1',
        text: 'اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ، وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ، وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيمِ، فَإِنَّكَ تَقْدِرُ وَلَا أَقْدِرُ، وَتَعْلَمُ وَلَا أَعْلَمُ، وَأَنْتَ عَلَّامُ الْغُيُوبِ، اللَّهُمَّ إِنْ كُنْتَ تَعْلَمُ أَنَّ هَذَا الْأَمْرَ خَيْرٌ لِي فِي دِينِي وَمَعَاشِي وَعَاقِبَةِ أَمْرِي فَاقْدُرْهُ لِي وَيَسِّرْهُ لِي ثُمَّ بَارِكْ لِي فِيهِ، وَإِنْ كُنْتَ تَعْلَمُ أَنَّ هَذَا الْأَمْرَ شَرٌّ لِي فِي دِينِي وَمَعَاشِي وَعَاقِبَةِ أَمْرِي فَاصْرِفْهُ عَنِّي وَاصْرِفْنِي عَنْهُ وَاقْدُرْ لِي الْخَيْرَ حَيْثُ كَانَ ثُمَّ أَرْضِنِي بِهِ',
        count: 1,
        virtue: 'يُقرأ بعد ركعتين من غير الفريضة عند الهمّ بأي أمر',
        source: 'صحيح البخاري',
      ),
      const ZikrItem(
        id: 'st2',
        text: 'اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا، وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا',
        count: 3,
        virtue: 'لتيسير الصعاب والاختبارات والأمور المتعسرة',
        source: 'ابن حبان',
      ),
    ]),
    ZikrSection('أدعية الوالدين والذرية', Icons.family_restroom, [
      const ZikrItem(
        id: 'fm1',
        text: 'رَّبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا',
        count: 3,
        virtue: 'الدعاء القرآني للوالدين',
        source: 'سورة الإسراء ٢٤',
      ),
      const ZikrItem(
        id: 'fm2',
        text: 'رَبَّنَا اغْفِرْ لِي وَلِوَالِدَيَّ وَلِلْمُؤْمِنِينَ يَوْمَ يَقُومُ الْحِسَابُ',
        count: 1,
        virtue: 'من دعاء إبراهيم عليه السلام',
        source: 'سورة إبراهيم ٤١',
      ),
      const ZikrItem(
        id: 'fm3',
        text: 'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا',
        count: 1,
        virtue: 'لصلاح الأسرة والذرية',
        source: 'سورة الفرقان ٧٤',
      ),
      const ZikrItem(
        id: 'fm4',
        text: 'رَبِّ اجْعَلْنِي مُقِيمَ الصَّلَاةِ وَمِنْ ذُرِّيَّتِي رَبَّنَا وَتَقَبَّلْ دُعَاءِ',
        count: 1,
        virtue: 'للثبات على الصلاة لك ولذريتك',
        source: 'سورة إبراهيم ٤٠',
      ),
    ]),
    ZikrSection('أدعية رمضان وعرفة وليلة القدر', Icons.nights_stay_outlined, [
      const ZikrItem(
        id: 'rm1',
        text: 'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
        count: 7,
        virtue: 'أفضل ما يُقال في العشر الأواخر وليلة القدر',
        source: 'الترمذي وابن ماجه',
      ),
      const ZikrItem(
        id: 'rm2',
        text: 'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
        count: 1,
        virtue: 'يُقال عند الإفطار في الصيام',
        source: 'أبو داود',
      ),
      const ZikrItem(
        id: 'rm3',
        text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
        count: 10,
        virtue: 'خير الدعاء دعاء يوم عرفة',
        source: 'الترمذي',
      ),
    ]),
    ZikrSection('أدعية المتوفى والتعزية', Icons.volunteer_activism_outlined, [
      const ZikrItem(
        id: 'mt1',
        text: 'اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ، وَعَافِهِ وَاعْفُ عَنْهُ، وَأَكْرِمْ نُزُلَهُ، وَوَسِّعْ مُدْخَلَهُ، وَاغْسِلْهُ بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ، وَنَقِّهِ مِنَ الْخَطَايَا كَمَا يُنَقَّى الثَّوْبُ الْأَبْيَضُ مِنَ الدَّنَسِ',
        count: 1,
        virtue: 'أجمع دعاء للميت في الصلاة وعند الزيارة',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'mt2',
        text: 'إِنَّ لِلَّهِ مَا أَخَذَ، وَلَهُ مَا أَعْطَى، وَكُلُّ شَيْءٍ عِنْدَهُ بِأَجَلٍ مُسَمًّى، فَلْتَصْبِرْ وَلْتَحْتَسِبْ',
        count: 1,
        virtue: 'أفضل صيغة للتعزية عند المصيبة',
        source: 'متفق عليه',
      ),
    ]),
    ZikrSection('أدعية قرآنية جامعة', Icons.auto_awesome, [
      const ZikrItem(id: 'qr1', text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ', count: 1, virtue: 'أكثر دعاء النبي ﷺ', source: 'سورة البقرة ٢٠١'),
      const ZikrItem(id: 'qr2', text: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ', count: 1, virtue: 'دعاء الثبات على الهداية', source: 'سورة آل عمران ٨'),
      const ZikrItem(id: 'qr3', text: 'رَبِّ اشْرَحْ لِي صَدْرِي وَيَسِّرْ لِي أَمْرِي وَاحْلُلْ عُقْدَةً مِنْ لِسَانِي يَفْقَهُوا قَوْلِي', count: 1, virtue: 'دعاء انشراح الصدر وفصاحة اللسان', source: 'سورة طه ٢٥-٢٨'),
      const ZikrItem(id: 'qr4', text: 'رَبِّ زِدْنِي عِلْمًا', count: 3, virtue: 'طلب الزيادة في العلم النافع', source: 'سورة طه ١١٤'),
      const ZikrItem(id: 'qr5', text: 'رَبَّنَا أَفْرِغْ عَلَيْنَا صَبْرًا وَثَبِّتْ أَقْدَامَنَا وَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ', count: 1, virtue: 'دعاء الصبر والثبات عند الشدائد', source: 'سورة البقرة ٢٥٠'),
      const ZikrItem(id: 'qr6', text: 'رَبِّ أَوْزِعْنِي أَنْ أَشْكُرَ نِعْمَتَكَ الَّتِي أَنْعَمْتَ عَلَيَّ وَعَلَى وَالِدَيَّ وَأَنْ أَعْمَلَ صَالِحًا تَرْضَاهُ', count: 1, virtue: 'دعاء الشكر والعمل الصالح', source: 'سورة النمل ١٩'),
    ]),
    ZikrSection('جوامع الدعاء النبوي', Icons.star_border, [
      const ZikrItem(
        id: 'jw1',
        text: 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
        count: 3,
        virtue: 'كان من أكثر دعاء النبي ﷺ للثبات',
        source: 'الترمذي',
      ),
      const ZikrItem(
        id: 'jw2',
        text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى',
        count: 1,
        virtue: 'أربع خصال تجمع خير الدنيا والدين',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'jw3',
        text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنَ الْخَيْرِ كُلِّهِ عَاجِلِهِ وَآجِلِهِ مَا عَلِمْتُ مِنْهُ وَمَا لَمْ أَعْلَمْ، وَأَعُوذُ بِكَ مِنَ الشَّرِّ كُلِّهِ عَاجِلِهِ وَآجِلِهِ مَا عَلِمْتُ مِنْهُ وَمَا لَمْ أَعْلَمْ',
        count: 1,
        virtue: 'من أجمع الجوامع في الدعاء',
        source: 'ابن ماجه وأحمد',
      ),
      const ZikrItem(
        id: 'jw4',
        text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ أَجْمَعِينَ',
        count: 10,
        virtue: 'من صلى على النبي ﷺ واحدة صلى الله عليه بها عشرًا',
        source: 'صحيح مسلم',
      ),
    ]),
    ZikrSection('الرقية الشرعية الشاملة', Icons.shield_outlined, [
      ZikrItem(id: 'rq1', text: fatiha, count: 1, virtue: 'أم الكتاب والرقية الشافية', source: 'سورة الفاتحة'),
      ZikrItem(id: 'rq2', text: kursi, count: 1, virtue: 'أعظم آية في كتاب الله للحفظ', source: 'سورة البقرة ٢٥٥'),
      ZikrItem(id: 'rq3', text: baqarahEnd, count: 1, virtue: 'كفاية وحفظ من الشرور', source: 'سورة البقرة ٢٨٥-٢٨٦'),
      ZikrItem(id: 'rq4', text: ikhlas, count: 3, virtue: 'تحصين بالتوحيد', source: 'سورة الإخلاص'),
      ZikrItem(id: 'rq5', text: falaq, count: 3, virtue: 'رقية من الحسد والسحر', source: 'سورة الفلق'),
      ZikrItem(id: 'rq6', text: nas, count: 3, virtue: 'رقية من الوساوس', source: 'سورة الناس'),
      const ZikrItem(
        id: 'rq7',
        text: 'بِسْمِ اللَّهِ أَرْقِيكَ، مِنْ كُلِّ شَيْءٍ يُؤْذِيكَ، مِنْ شَرِّ كُلِّ نَفْسٍ أَوْ عَيْنِ حَاسِدٍ، اللَّهُ يَشْفِيكَ، بِسْمِ اللَّهِ أَرْقِيكَ',
        count: 3,
        virtue: 'رقية جبريل عليه السلام للنبي ﷺ',
        source: 'صحيح مسلم',
      ),
      const ZikrItem(
        id: 'rq8',
        text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّةِ، مِنْ كُلِّ شَيْطَانٍ وَهَامَّةٍ، وَمِنْ كُلِّ عَيْنٍ لَامَّةٍ',
        count: 3,
        virtue: 'تعويذ الأبناء والنفس من العين والأذى',
        source: 'صحيح البخاري',
      ),
    ]),
  ];
}

// ---------- مفضلة الأذكار وأدعيتي الخاصة ----------
Set<String> get favAzkarIds => (prefs.getStringList('fav_azkar') ?? []).toSet();

Future<void> toggleFavZikr(String id) async {
  final set = favAzkarIds;
  set.contains(id) ? set.remove(id) : set.add(id);
  await prefs.setStringList('fav_azkar', set.toList());
}

List<Map<String, String>> loadCustomDuas() {
  final raw = prefs.getString('custom_duas');
  if (raw == null || raw.isEmpty) return [];
  try {
    return (jsonDecode(raw) as List).map((e) => Map<String, String>.from(e as Map)).toList();
  } catch (_) {
    return [];
  }
}

Future<void> saveCustomDuas(List<Map<String, String>> list) =>
    prefs.setString('custom_duas', jsonEncode(list));

// ---------- شاشة مكتبة الأذكار والأدعية ----------
class AzkarPage extends StatefulWidget {
  const AzkarPage({super.key});

  @override
  State<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends State<AzkarPage> {
  late final List<ZikrSection> _sections = buildAzkarSections();
  final _searchCtrl = TextEditingController();
  String _search = '';
  int _tab = 0; // 0: الأقسام، 1: المفضلة، 2: أدعيتي الخاصة

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCustomDua() async {
    final titleCtrl = TextEditingController();
    final textCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('إضافة دعاء خاص'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'عنوان الدعاء', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: textCtrl,
              maxLines: 4,
              minLines: 2,
              decoration: const InputDecoration(labelText: 'نص الدعاء', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true && textCtrl.text.trim().isNotEmpty) {
      final list = loadCustomDuas();
      list.insert(0, {
        'title': titleCtrl.text.trim().isEmpty ? 'دعاء خاص' : titleCtrl.text.trim(),
        'text': textCtrl.text.trim(),
      });
      await saveCustomDuas(list);
      if (mounted) {
        setState(() {});
        toast(context, 'تم حفظ الدعاء في «أدعيتي الخاصة»');
      }
    }
    titleCtrl.dispose();
    textCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qNorm = normalizeAr(_search.trim());
    final favIds = favAzkarIds;
    final allItems = [for (final s in _sections) for (final item in s.items) (s.title, item)];
    final searchMatches = qNorm.isEmpty
        ? const <(String, ZikrItem)>[]
        : allItems
            .where((e) =>
                normalizeAr(e.$2.text).contains(qNorm) ||
                normalizeAr(e.$2.virtue).contains(qNorm) ||
                normalizeAr(e.$1).contains(qNorm))
            .toList();
    final favMatches = allItems.where((e) => favIds.contains(e.$2.id)).toList();
    final customDuas = loadCustomDuas();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مكتبة الأذكار والأدعية'),
        actions: [
          IconButton(
            tooltip: 'أسماء الله الحسنى',
            icon: const Icon(Icons.stars_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NamesPage())),
          ),
        ],
      ),
      floatingActionButton: _tab == 2
          ? FloatingActionButton.extended(
              onPressed: _addCustomDua,
              icon: const Icon(Icons.add),
              label: const Text('إضافة دعاء'),
            )
          : null,
      body: Centered(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'ابحث في الأذكار والأدعية (رزق، كرب، سفر، شفاء)...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _search = '');
                          },
                        )
                      : null,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            if (qNorm.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 0, label: Text('الأقسام (${arabicNumber(_sections.length)})')),
                    ButtonSegment(value: 1, label: Text('المفضلة (${arabicNumber(favMatches.length)})')),
                    ButtonSegment(value: 2, label: Text('أدعيتي (${arabicNumber(customDuas.length)})')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (v) => setState(() => _tab = v.first),
                ),
              ),
            Expanded(
              child: qNorm.isNotEmpty
                  ? searchMatches.isEmpty
                      ? const Center(child: Text('لا توجد نتائج مطابقة'))
                      : ListView.builder(
                          padding: const EdgeInsets.all(10),
                          itemCount: searchMatches.length,
                          itemBuilder: (_, i) {
                            final (secTitle, item) = searchMatches[i];
                            return Card(
                              child: ListTile(
                                title: Text(item.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                                subtitle: Text('$secTitle${item.virtue.isNotEmpty ? ' • ${item.virtue}' : ''}'),
                                trailing: IconButton(
                                  icon: const Icon(Icons.copy, size: 20),
                                  onPressed: () async {
                                    await Clipboard.setData(ClipboardData(text: item.text));
                                    if (context.mounted) toast(context, 'تم نسخ الذكر');
                                  },
                                ),
                              ),
                            );
                          },
                        )
                  : _tab == 0
                      ? ListView.builder(
                          padding: const EdgeInsets.all(10),
                          itemCount: _sections.length,
                          itemBuilder: (_, i) {
                            final sec = _sections[i];
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: kGreen,
                                  foregroundColor: kGold,
                                  child: Icon(sec.icon),
                                ),
                                title: Text(sec.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text('${arabicNumber(sec.items.length)} ذكر ودعاء'),
                                trailing: const Icon(Icons.chevron_left),
                                onTap: () => Navigator.of(context)
                                    .push(MaterialPageRoute(builder: (_) => _ZikrDetailPage(section: sec)))
                                    .then((_) => setState(() {})),
                              ),
                            );
                          },
                        )
                      : _tab == 1
                          ? favMatches.isEmpty
                              ? const Center(child: Text('اضغط على أيقونة القلب داخل أي ذكر لحفظه هنا'))
                              : ListView.builder(
                                  padding: const EdgeInsets.all(10),
                                  itemCount: favMatches.length,
                                  itemBuilder: (_, i) {
                                    final (secTitle, item) = favMatches[i];
                                    return Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            Text(secTitle,
                                                style: const TextStyle(
                                                    color: kGreen, fontSize: 12, fontWeight: FontWeight.bold)),
                                            const SizedBox(height: 6),
                                            Text(item.text, style: const TextStyle(fontSize: 18, height: 1.8)),
                                            if (item.virtue.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text(item.virtue, style: const TextStyle(fontSize: 12)),
                                            ],
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(Icons.copy, size: 20),
                                                  onPressed: () async {
                                                    await Clipboard.setData(ClipboardData(text: item.text));
                                                    if (context.mounted) toast(context, 'تم النسخ');
                                                  },
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.favorite, color: Colors.red),
                                                  onPressed: () async {
                                                    await toggleFavZikr(item.id);
                                                    setState(() {});
                                                  },
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                )
                          : customDuas.isEmpty
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                      'احفظ هنا أدعيتك الشخصية ومن تحب أن تدعو لهم يوميًا بالضغط على «إضافة دعاء».',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(10),
                                  itemCount: customDuas.length,
                                  itemBuilder: (_, i) {
                                    final d = customDuas[i];
                                    return Card(
                                      child: ListTile(
                                        title: Text(d['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        subtitle: Padding(
                                          padding: const EdgeInsets.only(top: 6),
                                          child: Text(d['text'] ?? '', style: const TextStyle(fontSize: 16, height: 1.7)),
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                                          onPressed: () async {
                                            customDuas.removeAt(i);
                                            await saveCustomDuas(customDuas);
                                            setState(() {});
                                          },
                                        ),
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

class _ZikrDetailPage extends StatefulWidget {
  const _ZikrDetailPage({required this.section});
  final ZikrSection section;

  @override
  State<_ZikrDetailPage> createState() => _ZikrDetailPageState();
}

class _ZikrDetailPageState extends State<_ZikrDetailPage> {
  late final List<int> _rem = [for (final item in widget.section.items) item.count];
  double _fontSize = prefs.getDouble('azkar_font') ?? 20;

  @override
  Widget build(BuildContext context) {
    final items = widget.section.items;
    final doneCount = _rem.where((r) => r == 0).length;
    final favs = favAzkarIds;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.section.title),
        actions: [
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase),
            onPressed: () {
              setState(() => _fontSize = (_fontSize + 2).clamp(16, 32));
              prefs.setDouble('azkar_font', _fontSize);
            },
          ),
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease),
            onPressed: () {
              setState(() => _fontSize = (_fontSize - 2).clamp(16, 32));
              prefs.setDouble('azkar_font', _fontSize);
            },
          ),
          IconButton(
            tooltip: 'إعادة العداد',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              for (var i = 0; i < items.length; i++) {
                _rem[i] = items[i].count;
              }
            }),
          ),
        ],
      ),
      body: Centered(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: items.isEmpty ? 0 : doneCount / items.length,
              color: kGold,
              minHeight: 5,
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  final r = _rem[i];
                  final done = r == 0;
                  final isFav = favs.contains(item.id);
                  return Card(
                    color: done ? kGreen.withValues(alpha: .16) : null,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: done
                          ? null
                          : () {
                              haptic(strong: r == 1);
                              setState(() => _rem[i]--);
                            },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              item.text,
                              textAlign: TextAlign.justify,
                              style: TextStyle(fontSize: _fontSize, height: 1.9),
                            ),
                            if (item.virtue.isNotEmpty || item.source.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: kGold.withValues(alpha: .12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  [if (item.virtue.isNotEmpty) item.virtue, if (item.source.isNotEmpty) '(${item.source})']
                                      .join(' '),
                                  style: const TextStyle(fontSize: 12, height: 1.5),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Chip(
                                  avatar: Icon(done ? Icons.check_circle : Icons.touch_app,
                                      size: 18, color: done ? kGreen : kGold),
                                  label: Text(
                                    done ? 'تم بحمد الله' : 'متبقي ${arabicNumber(r)} / ${arabicNumber(item.count)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'المفضلة',
                                  icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                                      color: isFav ? Colors.red : null),
                                  onPressed: () async {
                                    await toggleFavZikr(item.id);
                                    setState(() {});
                                  },
                                ),
                                IconButton(
                                  tooltip: 'نسخ',
                                  icon: const Icon(Icons.copy, size: 20),
                                  onPressed: () async {
                                    await Clipboard.setData(ClipboardData(text: item.text));
                                    if (context.mounted) toast(context, 'تم نسخ الذكر');
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
