import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../constants/enums.dart';
import '../../constants/fonts.dart';
import '../../models/bookmark_model.dart';
import '../../models/verse_model.dart';
import '../../providers/bookmark_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/quran_provider.dart';
import '../../providers/surah_details_provider.dart';
import '../../widgets/bars/reading_page_bottom_bar.dart';
import '../../widgets/cards/new_verse_card.dart';

class TranslationScreen extends StatefulWidget {
  const TranslationScreen({Key? key}) : super(key: key);

  @override
  State<TranslationScreen> createState() => _TranslationScreenState();
}

class _TranslationScreenState extends State<TranslationScreen> {
  final ItemScrollController itemScrollController = ItemScrollController();
  final ItemPositionsListener itemPositionsListener =
      ItemPositionsListener.create();
  PlayerProvider? _playerRef;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      if (!mounted) return;
      itemScrollController.jumpTo(
          index: context.read<SurahDetailsProvider>().jumpToVerseIndex);
      itemPositionsListener.itemPositions.addListener(scrollListener);
      _playerRef = context.read<PlayerProvider>();
      _playerRef?.addListener(_onPlayerUpdate);
    });
  }

  @override
  void dispose() {
    itemPositionsListener.itemPositions.removeListener(scrollListener);
    _playerRef?.removeListener(_onPlayerUpdate);
    super.dispose();
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    final player = _playerRef;
    if (player != null && player.playerState == EPlayerState.playing) {
      itemScrollController.jumpTo(index: player.playerIndex);
    }
  }

  void scrollListener() {
    if (itemPositionsListener.itemPositions.value.isEmpty) return;
    var first = itemPositionsListener.itemPositions.value.first.index;
    var last = itemPositionsListener.itemPositions.value.last.index;
    var index = first <= last ? first : last;
    context.read<SurahDetailsProvider>().listenToTranslationScreenList(index);
  }

  @override
  Widget build(BuildContext context) {
    final verses = context.watch<SurahDetailsProvider>().displayedVerses;
    final pageTheme = context.watch<QuranProvider>().surahDetailsPageThemeColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: context.read<SurahDetailsProvider>().changeReadingMode,
        child: ScrollablePositionedList.builder(
          itemCount: verses.length,
          itemScrollController: itemScrollController,
          itemPositionsListener: itemPositionsListener,
          padding: const EdgeInsets.only(bottom: 24),
          physics: const ClampingScrollPhysics(),
          itemBuilder: (context, index) {
            final verse = verses[index];
            final showBasmala = verse.verseNumber == 1 &&
                verse.surahId != 1 &&
                verse.surahId != 9;

            return Column(
              children: [
                if (showBasmala)
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 16),
                    child: SvgPicture.asset(
                      'assets/icons/bismillah_calligraphy.svg',
                      height: 38,
                      colorFilter: ColorFilter.mode(
                        pageTheme.textColor,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                buildVerseCard(index, verse, context),
                if (index == verses.length - 1)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: ReadingPageBottomBar(),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  VerseCard buildVerseCard(int index, VerseModel verse, BuildContext context) {
    return VerseCard(
      verseModel: verse,
      arabicFontFamily: Fonts.amiriQuran,
      verseTranslations: context
          .watch<QuranProvider>()
          .translationService
          .translationsOfVerse(verse.id!),
      readOptions: context.watch<QuranProvider>().localSetting.readOptions,
      textScaleFactor:
          context.watch<QuranProvider>().localSetting.textScaleFactor,
      translationFontFamily: Fonts.getTranslationFont(
          context.watch<QuranProvider>().localSetting.fontType),
      isPlaying:
          context.watch<PlayerProvider>().isPlayingVerse(verse.verseKey ?? ""),
      playFunction: (verse, isPlaying) {
        context.read<SurahDetailsProvider>().onTapVerseCardPlayOrPause(
              index,
              isPlaying,
            );
      },
      isFavorite: context.watch<FavoritesProvider>().isFavoriteVerse(verse),
      favoriteFunction: context.read<FavoritesProvider>().onTapFavoriteButton,
      isBookmark: context.watch<BookmarkProvider>().isBookmark(
            BookMarkModel(bookmarkType: EBookMarkType.verse, verseModel: verse),
          ),
      bookmarkFunction: context.read<BookmarkProvider>().onTapBookMarkButton,
      shareFunction: (verseModel) {
        context.read<SurahDetailsProvider>().shareVerse(verseModel, index);
      },
      selectedVerseKey: context.watch<SurahDetailsProvider>().selectedVerseKey,
      changeSelectedVerseKey:
          context.read<SurahDetailsProvider>().changeSelectedVerseKey,
    );
  }
}
