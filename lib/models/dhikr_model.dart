class DhikrItem {
  final String id;
  final String title;
  final String arabicTitle;
  final String arabic;
  final String meaning;
  final int target; // 0 means unlimited (∞)
  int count;

  DhikrItem({
    required this.id,
    required this.title,
    this.arabicTitle = '',
    required this.arabic,
    this.meaning = '',
    required this.target,
    this.count = 0,
  });

  /// Short Arabic label for the list row: uses explicit [arabicTitle] if set,
  /// otherwise falls back to the first 3 words of [arabic].
  String get displayArabicTitle {
    if (arabicTitle.trim().isNotEmpty) return arabicTitle.trim();
    final firstLine = arabic.trim().split('\n').first.trim();
    if (firstLine.isEmpty) return '';
    final words = firstLine.split(RegExp(r'\s+'));
    if (words.length <= 3) return firstLine;
    return '${words.take(3).join(' ')}…';
  }

  factory DhikrItem.fromJson(Map<String, dynamic> json) => DhikrItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        arabicTitle: json['arabicTitle'] as String? ?? '',
        arabic: json['arabic'] as String? ?? '',
        meaning: json['meaning'] as String? ?? '',
        target: (json['target'] as num?)?.toInt() ?? 33,
        count: (json['count'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'arabicTitle': arabicTitle,
        'arabic': arabic,
        'meaning': meaning,
        'target': target,
        'count': count,
      };
}

List<DhikrItem> buildDefaultDhikrList() => [
      // Core Tasbih
      DhikrItem(
        id: 'subhanallah',
        title: 'SubhanAllah',
        arabicTitle: 'سبحان الله',
        arabic: 'سُبْحَانَ اللَّهِ',
        meaning: 'Glory be to Allah.',
        target: 33,
      ),
      DhikrItem(
        id: 'alhamdulillah',
        title: 'Alhamdulillah',
        arabicTitle: 'الحمد لله',
        arabic: 'الْحَمْدُ لِلَّهِ',
        meaning: 'All praise is for Allah.',
        target: 33,
      ),
      DhikrItem(
        id: 'allahuakbar',
        title: 'Allahu Akbar',
        arabicTitle: 'الله أكبر',
        arabic: 'اللَّهُ أَكْبَرُ',
        meaning: 'Allah is the Greatest.',
        target: 33,
      ),
      // Istighfar & Salawat
      DhikrItem(
        id: 'istighfar',
        title: 'Istighfar',
        arabicTitle: 'الاستغفار',
        arabic: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
        meaning: 'I seek the forgiveness of Allah the Almighty and repent to Him.',
        target: 100,
      ),
      DhikrItem(
        id: 'salawat',
        title: 'Salawat',
        arabicTitle: 'الصلوات',
        arabic: 'صَلَّى اللَّهُ عَلَىٰ سَيِّدِنَا مُحَمَّدٍ',
        meaning: 'May Allah send blessings upon our master Muhammad.',
        target: 100,
      ),
      DhikrItem(
        id: 'nariyah',
        title: 'Salat al-Nariyah',
        arabicTitle: 'الصلاة النارية',
        arabic:
            'اللَّهُمَّ صَلِّ صَلَاةً كَامِلَةً وَسَلِّمْ سَلَامًا تَامًّا عَلَىٰ سَيِّدِنَا مُحَمَّدٍ الَّذِي تَنْحَلُّ بِهِ الْعُقَدُ، وَتَنْفَرِجُ بِهِ الْكُرَبُ، وَتُقْضَىٰ بِهِ الْحَوَائِجُ، وَتُنَالُ بِهِ الرَّغَائِبُ وَحُسْنُ الْخَوَاتِيمِ، وَيُسْتَسْقَى الْغَمَامُ بِوَجْهِهِ الْكَرِيمِ، وَعَلَىٰ آلِهِ وَصَحْبِهِ فِي كُلِّ لَمْحَةٍ وَنَفَسٍ بِعَدَدِ كُلِّ مَعْلُومٍ لَكَ',
        meaning:
            'O Allah, send complete blessings and perfect peace upon our master Muhammad, through whom knots are untied, distress is relieved, needs are fulfilled, cherished hopes and good endings are attained, and rain is sought by his noble countenance; and upon his family and companions, in every glance and breath, to the number of all things known to You.',
        target: 11,
      ),
      // Daily Protection & Adhkar
      DhikrItem(
        id: 'morning_evening_4',
        title: 'Morning & Evening',
        arabicTitle: 'أذكار الصباح والمساء',
        arabic:
            'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ، وَهُوَ السَّمِيعُ الْعَلِيمُ (٣)\n\nأَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ (٣)\n\nسُبْحَانَ اللَّهِ وَبِحَمْدِهِ، عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ (٣)\n\nرَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا وَرَسُولًا (٣)',
        meaning:
            '• In the name of Allah, with whose name nothing in the earth or sky can harm; He is the All-Hearing, All-Knowing. (3x)\n• I seek refuge in the perfect words of Allah from the evil of what He created. (3x)\n• Glory and praise be to Allah, by the number of His creation, His pleasure, the weight of His Throne, and the ink of His words. (3x)\n• I am pleased with Allah as my Lord, Islam as my religion, and Muhammad ﷺ as my Prophet and Messenger. (3x)',
        target: 3,
      ),
      DhikrItem(
        id: 'hasbiyallah',
        title: 'HasbiyAllah',
        arabicTitle: 'حسبي الله',
        arabic:
            'حَسْبِيَ اللَّهُ لَا إِلَـٰهَ إِلَّا هُوَ، عَلَيْهِ تَوَكَّلْتُ، وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ',
        meaning:
            'Allah is sufficient for me; there is no deity except Him. In Him I put my trust, and He is the Lord of the Mighty Throne.',
        target: 7,
      ),
      DhikrItem(
        id: 'afiyah',
        title: 'Afiyah',
        arabicTitle: 'دعاء العافية',
        arabic:
            'اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَـٰهَ إِلَّا أَنْتَ',
        meaning:
            'O Allah, grant me well-being in my body, my hearing, and my sight. There is no deity worthy of worship except You.',
        target: 3,
      ),
      DhikrItem(
        id: 'leaving_home',
        title: 'Leaving Home',
        arabicTitle: 'دعاء الخروج',
        arabic:
            'بِسْمِ اللَّهِ، تَوَكَّلْتُ عَلَى اللَّهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ. اللَّهُمَّ إِنِّي أَعُوذُ بِكَ أَنْ أَضِلَّ أَوْ أُضَلَّ، أَوْ أَزِلَّ أَوْ أُزَلَّ، أَوْ أَظْلِمَ أَوْ أُظْلَمَ، أَوْ أَجْهَلَ أَوْ يُجْهَلَ عَلَيَّ',
        meaning:
            'In the name of Allah, I place my trust in Allah; there is no power or strength except through Allah. O Allah, I seek refuge in You lest I stray or be led astray, slip or be made to slip, wrong or be wronged, or act ignorantly or be treated ignorantly.',
        target: 1,
      ),
      // Duas & Munajat
      DhikrItem(
        id: 'hawli_wa_quwwati',
        title: 'Seeking Aid',
        arabicTitle: 'طلب العون',
        arabic:
            'اللَّهُمَّ إِنِّي أَتَبَرَّأُ مِنْ حَوْلِي وَقُوَّتِي، وَأَلْتَجِئُ إِلَىٰ حَوْلِكَ وَقُوَّتِكَ. اللَّهُمَّ أَعِنِّي وَلَا تُعِنْ عَلَيَّ، وَانْصُرْنِي وَلَا تَنْصُرْ عَلَيَّ، وَاهْدِنِي وَيَسِّرِ الْهُدَىٰ لِي',
        meaning:
            'O Allah, I disown my own strength and power and seek refuge in Yours. Help me and do not help against me; grant me victory and do not grant victory against me; guide me and make guidance easy for me.',
        target: 3,
      ),
      DhikrItem(
        id: 'sajdah_dua',
        title: 'Prostration',
        arabicTitle: 'دعاء السجود',
        arabic:
            'اللَّهُمَّ لَكَ سَجَدْتُ، وَبِكَ آمَنْتُ، وَلَكَ أَسْلَمْتُ، سَجَدَ وَجْهِيَ لِلَّذِي خَلَقَهُ وَصَوَّرَهُ، وَشَقَّ سَمْعَهُ وَبَصَرَهُ، تَبَارَكَ اللَّهُ أَحْسَنُ الْخَالِقِينَ',
        meaning:
            'O Allah, to You I prostrate, in You I believe, and to You I submit. My face prostrates to the One who created and shaped it and opened its hearing and sight. Blessed is Allah, the best of creators.',
        target: 1,
      ),
      DhikrItem(
        id: 'istirja',
        title: 'Difficulty',
        arabicTitle: 'الاسترجاع',
        arabic:
            'إِنَّا لِلَّهِ وَإِنَّا إِلَيْهِ رَاجِعُونَ، اللَّهُمَّ أْجُرْنِي فِي مُصِيبَتِي، وَأَخْلِفْ لِي خَيْرًا مِنْهَا',
        meaning:
            'Indeed, we belong to Allah and to Him we return. O Allah, reward me in my calamity and replace it with something better.',
        target: 1,
      ),
      DhikrItem(
        id: 'ilahi_lastu',
        title: 'Ilahi Lastu',
        arabicTitle: 'إلهي لست للفردوس',
        arabic:
            'إِلٰهِي لَسْتُ لِلْفِرْدَوْسِ أَهْلًا — وَلَا أَقْوَىٰ عَلَىٰ نَارِ الْجَحِيمِ\nفَهَبْ لِي تَوْبَةً وَاغْفِرْ ذُنُوبِي — فَإِنَّكَ غَافِرُ الذَّنْبِ الْعَظِيمِ\nذُنُوبِي مِثْلُ أَعْدَادِ الرِّمَالِ — فَهَبْ لِي تَوْبَةً يَا ذَا الْجَلَالِ\nوَعُمْرِي نَاقِصٌ فِي كُلِّ يَوْمٍ — وَذَنْبِي زَائِدٌ كَيْفَ احْتِمَالِي\nإِلٰهِي عَبْدُكَ الْعَاصِي أَتَاكَ — مُقِرًّا بِالذُّنُوبِ وَقَدْ دَعَاكَ\nفَإِنْ تَغْفِرْ فَأَنْتَ لِذَاكَ أَهْلٌ — فَإِنْ تَطْرُدْ فَمَنْ يَرْجُو سِوَاكَ',
        meaning:
            'My Lord, I am not worthy of Paradise, nor can I bear the Fire. Grant me repentance and forgive my sins, for You are the Forgiver of great sins. My sins are like grains of sand, my life grows shorter daily while my sins grow; how can I bear it? Your sinful servant comes confessing and calling on You: if You forgive, You are worthy of that; if You turn me away, who else can I hope in?',
        target: 1,
      ),
      // Free Counter
      DhikrItem(
        id: 'open_counter',
        title: 'Open Counter',
        arabicTitle: '',
        arabic: '',
        meaning: 'Tap anywhere to count freely.',
        target: 0,
      ),
    ];
