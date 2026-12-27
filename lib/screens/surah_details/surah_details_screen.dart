import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';
import 'package:the_open_quran/screens/surah_details/reading_screen.dart';
import 'package:the_open_quran/screens/surah_details/translation_screen.dart';

import '../../providers/player_provider.dart';
import '../../providers/quran_provider.dart';
import '../../providers/surah_details_provider.dart';
import '../../widgets/animation/fade_indexed_stack.dart';
import '../../widgets/app_bars/secondary_app_bar.dart';
import '../../widgets/bars/play_bar.dart';

class SurahDetailsScreen extends StatefulWidget {
  const SurahDetailsScreen({Key? key}) : super(key: key);

  @override
  State<SurahDetailsScreen> createState() => _SurahDetailsScreenState();
}

class _SurahDetailsScreenState extends State<SurahDetailsScreen> {
  @override
  Widget build(BuildContext context) {
    final bgColor = context.select<QuranProvider, Color>(
      (p) => p.surahDetailsPageThemeColor.backgroundColor,
    );

    return Scaffold(
      backgroundColor: bgColor,
      appBar: buildAppBar(),
      body: Column(
        children: [
          Expanded(child: buildTranslationOrReading),
          const PlayBar(padding: EdgeInsets.only(bottom: kSizeXL)),
        ],
      ),
    );
  }

  PreferredSizeWidget buildAppBar() => SecondaryAppBar(
        title: context.select<SurahDetailsProvider, String>((p) => p.appBarTitle),
        subTitle: context.select<SurahDetailsProvider, String>((p) => p.appBarDescription),
        isActiveSoundIcon: context.select<PlayerProvider, bool>((p) => p.player.playing),
        onTapSound: context.read<SurahDetailsProvider>().onTapSoundIcon,
        isBookmarked: context.select<SurahDetailsProvider, bool>((p) => p.appBarBookmarkActive),
        onTapBookmark: context.read<SurahDetailsProvider>().onTapAppBarBookmarkIcon,
      );

  /// Switch toggles [EQuranType.translation] and [EQuranType.reading]
  Widget get buildTranslationOrReading {
    final quranTypeIndex = context.select<QuranProvider, int>(
      (p) => p.localSetting.quranType.index,
    );
    return FadeIndexedStack(
      index: quranTypeIndex,
      children: const [
        TranslationScreen(),
        ReadingScreen(),
      ],
    );
  }
}
