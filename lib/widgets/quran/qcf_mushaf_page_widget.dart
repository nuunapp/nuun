import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../constants/colors.dart';
import '../../constants/fonts.dart';
import '../../models/mushaf_backgrund_model.dart';
import '../../models/verse_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/quran_provider.dart';
import '../../services/qcf_page_service.dart';

class QcfMushafPageWidget extends StatefulWidget {
  final int pageNumber;
  final SurahDetailsPageThemeModel pageTheme;
  final double zoom;
  final double livePinchFactor;
  final bool isPinching;
  final int trackedWordIndex;
  final bool hideUpcomingWords;
  final void Function(int flatIndex)? onLongPressWord;

  const QcfMushafPageWidget({
    Key? key,
    required this.pageNumber,
    required this.pageTheme,
    this.zoom = 1.0,
    this.livePinchFactor = 1.0,
    this.isPinching = false,
    this.trackedWordIndex = -1,
    this.hideUpcomingWords = false,
    this.onLongPressWord,
  }) : super(key: key);

  @override
  State<QcfMushafPageWidget> createState() => _QcfMushafPageWidgetState();
}

class _SurahWordBlock {
  final int? startingSurahId;
  final List<QcfWordItem> items;
  _SurahWordBlock(this.startingSurahId, this.items);
}

class _QcfMushafPageWidgetState extends State<QcfMushafPageWidget> {
  late Future<QcfPageData> _pageFuture;
  final List<TapGestureRecognizer> _tapRecognizers = [];

  void _disposeTapRecognizers() {
    for (final r in _tapRecognizers) {
      r.dispose();
    }
    _tapRecognizers.clear();
  }

  @override
  void initState() {
    super.initState();
    _pageFuture = QcfPageService.loadPage(widget.pageNumber);
    QcfPageService.preloadNeighbors(widget.pageNumber);
  }

  @override
  void didUpdateWidget(covariant QcfMushafPageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _pageFuture = QcfPageService.loadPage(widget.pageNumber);
      QcfPageService.preloadNeighbors(widget.pageNumber);
    }
  }

  @override
  void dispose() {
    _disposeTapRecognizers();
    super.dispose();
  }

  void _showWordMeaningSheet(BuildContext context, QcfWordItem item) {
    if (widget.isPinching) return;
    final quran = context.read<QuranProvider>();
    final parts = item.verseKey.split(':');
    final surahId = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final verseNum = parts.length == 2 ? int.tryParse(parts[1]) : null;

    String surahName = '';
    String ayahTranslation = '';
    VerseModel? tappedVerse;
    if (surahId != null &&
        verseNum != null &&
        surahId >= 1 &&
        surahId <= quran.surahs.length) {
      final surah = quran.surahs[surahId - 1];
      surahName = surah.nameSimple ?? '';
      if (verseNum >= 1 && verseNum <= surah.verses.length) {
        final v = surah.verses[verseNum - 1];
        tappedVerse = v;
        if (v.id != null) {
          final trs = quran.translationService.translationsOfVerse(v.id!);
          if (trs.isNotEmpty) {
            ayahTranslation = trs.first.text ?? '';
          }
        }
      }
    }

    final showWordBlock =
        !item.isEndMarker && item.arabic.isNotEmpty && item.meaning.isNotEmpty;
    if (!showWordBlock && ayahTranslation.isEmpty) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.black3 : AppColors.beigeSurface;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final border = isDark ? Colors.white12 : AppColors.beigeBorder;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: muted.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        surahName.isNotEmpty
                            ? '$surahName · ${item.verseKey}'
                            : item.verseKey,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                          color: muted,
                        ),
                      ),
                    ),
                    if (tappedVerse != null)
                      Consumer<PlayerProvider>(
                        builder: (_, player, __) {
                          final playingThis = player.isPlayingVerse(
                                  tappedVerse!.verseKey ?? '') &&
                              player.player.playing;
                          return InkWell(
                            onTap: () {
                              player.onTapPlayOrPause(
                                0,
                                playingThis,
                                [tappedVerse!],
                              );
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    playingThis
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 18,
                                    color: ink,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    playingThis ? 'Pause' : 'Play ayah',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
                if (showWordBlock) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          item.meaning,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        item.arabic,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: Fonts.scheherazade,
                          fontSize: 28,
                          height: 1.3,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ],
                if (ayahTranslation.isNotEmpty) ...[
                  if (showWordBlock)
                    Divider(color: border.withOpacity(0.8), height: 22)
                  else
                    const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: SingleChildScrollView(
                      child: Text(
                        ayahTranslation,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.55,
                          color: ink.withOpacity(0.9),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCenteredPage = widget.pageNumber == 1 || widget.pageNumber == 2;
    // Fast-path: render synchronously on Frame 0 when already in memory (zero spinner flash!)
    final cached = QcfPageService.getCachedPage(widget.pageNumber);
    if (cached != null) {
      return _buildPageContent(context, cached, isCenteredPage);
    }

    return FutureBuilder<QcfPageData>(
      future: _pageFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: widget.pageTheme.textColor.withOpacity(0.35),
              ),
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Could not load page ${widget.pageNumber}',
                  style: TextStyle(color: widget.pageTheme.transparentTextColor),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _pageFuture = QcfPageService.loadPage(widget.pageNumber);
                    });
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        return _buildPageContent(context, snapshot.data!, isCenteredPage);
      },
    );
  }

  Widget _buildPageContent(
    BuildContext context,
    QcfPageData data,
    bool isCenteredPage,
  ) {
    final isZoomed = widget.zoom > 1.01;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            (constraints.maxWidth - (isCenteredPage ? 48 : 28))
                .clamp(220.0, 900.0);
        final pageBody = isZoomed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: _buildReflowedBlocks(
                  context,
                  data,
                  isCenteredPage,
                  availableWidth,
                ),
              )
            : SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _buildLines(context, data, isCenteredPage),
                  ),
                ),
              );

        if (!isZoomed) {
          // Lift Mushaf block cleanly upward to match the compact 48px header
          return RepaintBoundary(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isCenteredPage ? 24 : 14,
                0,
                isCenteredPage ? 24 : 14,
                10,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Align(
                      alignment: isCenteredPage
                          ? const Alignment(0, -0.25)
                          : const Alignment(0, -0.55),
                      child: Transform.scale(
                        scale: widget.livePinchFactor,
                        alignment: Alignment.center,
                        child: pageBody,
                      ),
                    ),
                  ),
                  Text(
                    '${widget.pageNumber}',
                    style: TextStyle(
                      fontSize: 12,
                      color: widget.pageTheme.transparentTextColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return RepaintBoundary(
          child: SingleChildScrollView(
            physics: widget.isPinching
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: isCenteredPage ? 24 : 14,
              vertical: isCenteredPage ? 16 : 8,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight:
                    constraints.maxHeight - (isCenteredPage ? 32 : 16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Transform.scale(
                    scale: widget.livePinchFactor,
                    alignment: Alignment.center,
                    child: pageBody,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Text(
                      '${widget.pageNumber}',
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.pageTheme.transparentTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWordWidget(
    BuildContext context,
    QcfWordItem item,
    String fontFamily,
    double fontSize,
    int flatIndex,
  ) {
    final isTracked =
        widget.trackedWordIndex >= 0 && flatIndex == widget.trackedWordIndex;
    final isHidden = widget.hideUpcomingWords &&
        !item.isEndMarker &&
        flatIndex > widget.trackedWordIndex;

    Widget glyph = Text(
      item.glyph,
      maxLines: 1,
      softWrap: false,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: fontSize,
        height: 1.45,
        color: isHidden
            ? widget.pageTheme.textColor.withOpacity(0.08)
            : widget.pageTheme.textColor,
      ),
    );

    if (isTracked) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final accent = isDark ? AppColors.accentDark : AppColors.accentLight;
      glyph = Container(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: accent.withOpacity(isDark ? 0.24 : 0.14),
          borderRadius: BorderRadius.circular(5),
        ),
        child: glyph,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showWordMeaningSheet(context, item),
      onLongPress: widget.onLongPressWord != null
          ? () => widget.onLongPressWord!(flatIndex)
          : null,
      child: glyph,
    );
  }

  List<Widget> _buildReflowedBlocks(
    BuildContext context,
    QcfPageData data,
    bool isCenteredPage,
    double availableWidth,
  ) {
    final surahs = context.read<QuranProvider>().surahs;
    final blocks = <_SurahWordBlock>[];

    for (final line in data.lines) {
      final lineItems = line.wordItems.isNotEmpty
          ? line.wordItems
          : line.words.map((g) => QcfWordItem(glyph: g, verseKey: '')).toList();
      if (line.startingSurahId != null || blocks.isEmpty) {
        blocks.add(_SurahWordBlock(line.startingSurahId, [...lineItems]));
      } else {
        blocks.last.items.addAll(lineItems);
      }
    }

    final widthScale = (availableWidth / 360.0).clamp(0.88, 1.35);
    final baseFontSize = (isCenteredPage ? 26.0 : 22.0) * widthScale;
    final fontSize = baseFontSize * widget.zoom;
    final wordGap = (isCenteredPage ? 4.8 : 4.0) * widget.zoom;
    final lineGap = (isCenteredPage ? 10.0 : 6.0) * widget.zoom;
    final bismillahScale = widget.zoom.clamp(1.0, 1.45);

    final widgets = <Widget>[];
    int flatIdx = 0;
    for (final block in blocks) {
      if (block.startingSurahId != null) {
        final sid = block.startingSurahId!;
        if (widgets.isNotEmpty) {
          final surahLabel = (sid >= 1 && sid <= surahs.length)
              ? (surahs[sid - 1].nameSimple ?? '')
              : '';
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                top: 22 * bismillahScale,
                bottom: 10 * bismillahScale,
              ),
              child: Text(
                surahLabel,
                style: TextStyle(
                  fontSize: 13 * bismillahScale,
                  letterSpacing: 0.6,
                  color: widget.pageTheme.transparentTextColor,
                ),
              ),
            ),
          );
        }
        if (sid != 1 && sid != 9) {
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                top: widgets.isEmpty ? 8 : 4,
                bottom: (isCenteredPage ? 20 : 14) * bismillahScale,
              ),
              child: SvgPicture.asset(
                'assets/icons/bismillah_calligraphy.svg',
                height: (isCenteredPage ? 44 : 34) * bismillahScale,
                colorFilter: ColorFilter.mode(
                  widget.pageTheme.textColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          );
        }
      }

      widgets.add(
        SizedBox(
          width: double.infinity,
          child: Wrap(
            direction: Axis.horizontal,
            textDirection: TextDirection.rtl,
            alignment: WrapAlignment.center,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: wordGap,
            runSpacing: lineGap,
            children: [
              for (final item in block.items)
                _buildWordWidget(
                    context, item, data.fontFamily, fontSize, flatIdx++),
            ],
          ),
        ),
      );
    }

    return widgets;
  }

  List<Widget> _buildLines(
    BuildContext context,
    QcfPageData data,
    bool isCenteredPage,
  ) {
    _disposeTapRecognizers();
    final surahs = context.read<QuranProvider>().surahs;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentDark : AppColors.accentLight;
    final widgets = <Widget>[];
    int flatIdx = 0;

    for (final line in data.lines) {
      if (line.startingSurahId != null) {
        final sid = line.startingSurahId!;
        if (widgets.isNotEmpty) {
          final surahLabel = (sid >= 1 && sid <= surahs.length)
              ? (surahs[sid - 1].nameSimple ?? '')
              : '';
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10),
              child: Text(
                surahLabel,
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 0.6,
                  color: widget.pageTheme.transparentTextColor,
                ),
              ),
            ),
          );
        }
        if (sid != 1 && sid != 9) {
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                top: widgets.isEmpty ? 8 : 4,
                bottom: isCenteredPage ? 20 : 12,
              ),
              child: SvgPicture.asset(
                'assets/icons/bismillah_calligraphy.svg',
                height: isCenteredPage ? 44 : 34,
                colorFilter: ColorFilter.mode(
                  widget.pageTheme.textColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          );
        }
      }

      final fontSize = isCenteredPage ? 27.0 : 24.0;
      final lineItems = line.wordItems.isNotEmpty
          ? line.wordItems
          : line.words.map((g) => QcfWordItem(glyph: g, verseKey: '')).toList();

      // Render each Mushaf line as a single lightweight RichText (15 widgets/page instead of ~450)
      final spans = <InlineSpan>[];
      for (int i = 0; i < lineItems.length; i++) {
        final item = lineItems[i];
        final thisIdx = flatIdx++;
        final isTracked =
            widget.trackedWordIndex >= 0 && thisIdx == widget.trackedWordIndex;
        final isHidden = widget.hideUpcomingWords &&
            !item.isEndMarker &&
            thisIdx > widget.trackedWordIndex;
        final wordText = (i < lineItems.length - 1) ? '${item.glyph} ' : item.glyph;

        if (isTracked || widget.onLongPressWord != null) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _showWordMeaningSheet(context, item),
                onLongPress: widget.onLongPressWord != null
                    ? () => widget.onLongPressWord!(thisIdx)
                    : null,
                child: Container(
                  padding: isTracked
                      ? const EdgeInsets.symmetric(horizontal: 2)
                      : EdgeInsets.zero,
                  decoration: isTracked
                      ? BoxDecoration(
                          color: accent.withOpacity(isDark ? 0.24 : 0.14),
                          borderRadius: BorderRadius.circular(5),
                        )
                      : null,
                  child: Text(
                    wordText,
                    maxLines: 1,
                    softWrap: false,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: data.fontFamily,
                      fontSize: fontSize,
                      height: 1.45,
                      color: isHidden
                          ? widget.pageTheme.textColor.withOpacity(0.08)
                          : widget.pageTheme.textColor,
                    ),
                  ),
                ),
              ),
            ),
          );
        } else {
          final recognizer = TapGestureRecognizer()
            ..onTap = () => _showWordMeaningSheet(context, item);
          _tapRecognizers.add(recognizer);
          spans.add(
            TextSpan(
              text: wordText,
              recognizer: recognizer,
              style: TextStyle(
                color: isHidden
                    ? widget.pageTheme.textColor.withOpacity(0.08)
                    : widget.pageTheme.textColor,
              ),
            ),
          );
        }
      }

      widgets.add(
        Padding(
          padding: EdgeInsets.symmetric(vertical: isCenteredPage ? 6.0 : 3.5),
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: data.fontFamily,
                fontSize: fontSize,
                height: 1.45,
                color: widget.pageTheme.textColor,
              ),
              children: spans,
            ),
            maxLines: 1,
            softWrap: false,
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    }

    return widgets;
  }
}
