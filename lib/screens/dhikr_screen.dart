import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../constants/colors.dart';
import '../constants/fonts.dart';
import '../database/local_db.dart';
import '../providers/dhikr_provider.dart';
import '../providers/voice_provider.dart';
import '../services/quran_word_aligner.dart';
import '../widgets/app_bars/primary_app_bar.dart';

/// Main Dhikr tab: Quran-style clean hairline list with search & + Add.
/// Tapping any dhikr opens the dedicated full-screen blind tap counter.
class DhikrScreen extends StatefulWidget {
  const DhikrScreen({Key? key}) : super(key: key);

  @override
  State<DhikrScreen> createState() => _DhikrScreenState();
}

class _DhikrScreenState extends State<DhikrScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCounter(
      BuildContext context, DhikrProvider dhikr, int index) async {
    dhikr.select(index);
    LocalDb.setLastTabIndex(1);
    LocalDb.setLastRoute({'type': 'dhikr', 'index': index});
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DhikrCounterScreen()),
    );
    LocalDb.setLastRoute(null);
  }

  @override
  Widget build(BuildContext context) {
    final dhikr = context.watch<DhikrProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final border = isDark ? Colors.white10 : AppColors.beigeBorder;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    final q = _query.trim().toLowerCase();
    final filteredIndices = <int>[];
    for (int i = 0; i < dhikr.items.length; i++) {
      final d = dhikr.items[i];
      if (q.isEmpty ||
          d.title.toLowerCase().contains(q) ||
          d.arabicTitle.contains(q) ||
          d.arabic.contains(q) ||
          d.meaning.toLowerCase().contains(q)) {
        filteredIndices.add(i);
      }
    }

    return Scaffold(
      appBar: const PrimaryAppBar(title: 'Nūn'),
      body: Column(
        children: [
          // Compact search + Add bar (matches Home proportions)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border, width: 0.7),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, size: 18, color: muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            style: TextStyle(fontSize: 14, color: ink),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'Search dhikr & duas…',
                              hintStyle: TextStyle(fontSize: 14, color: muted),
                            ),
                            cursorColor: ink,
                          ),
                        ),
                        if (_query.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            child: Icon(Icons.close_rounded,
                                size: 17, color: muted),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => openDhikrFormDialog(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border, width: 0.7),
                    ),
                    child: Icon(Icons.add_rounded, size: 20, color: ink),
                  ),
                ),
              ],
            ),
          ),

          // Clean Quran-style hairline dhikr list
          Expanded(
            child: filteredIndices.isEmpty
                ? Center(
                    child: Text(
                      'No matching dhikr',
                      style: TextStyle(fontSize: 13.5, color: muted),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredIndices.length,
                    itemBuilder: (ctx, pos) {
                      final idx = filteredIndices[pos];
                      final item = dhikr.items[idx];
                      final arabicLabel = item.displayArabicTitle;
                      final countLabel = item.target > 0
                          ? '${item.count}/${item.target}'
                          : '${item.count}/∞';
                      return InkWell(
                        onTap: () => _openCounter(context, dhikr, idx),
                        onLongPress: () =>
                            openDhikrFormDialog(context, editIndex: idx),
                        hoverColor: Colors.transparent,
                        child: Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: border, width: 0.7),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      countLabel,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (arabicLabel.isNotEmpty) ...[
                                const SizedBox(width: 12),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                            0.46,
                                  ),
                                  child: Transform.translate(
                                    offset: const Offset(0, -2.5),
                                    child: Text(
                                      arabicLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.rtl,
                                      textHeightBehavior:
                                          const TextHeightBehavior(
                                        applyHeightToFirstAscent: false,
                                        applyHeightToLastDescent: false,
                                      ),
                                      style: TextStyle(
                                        fontFamily: Fonts.amiriQuran,
                                        fontSize: 16.5,
                                        height: 1.15,
                                        color: isDark
                                            ? AppColors.grey
                                            : AppColors.beigeInk
                                                .withOpacity(0.88),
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
                  ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen blind tap counter opened when tapping a Dhikr from the list.
class DhikrCounterScreen extends StatefulWidget {
  const DhikrCounterScreen({Key? key}) : super(key: key);

  @override
  State<DhikrCounterScreen> createState() => _DhikrCounterScreenState();
}

class _DhikrCounterScreenState extends State<DhikrCounterScreen> {
  bool _showMeaning = false;
  bool _tapFlash = false;
  bool _voiceCounting = false;
  DateTime _lastVoiceCount = DateTime.fromMillisecondsSinceEpoch(0);
  VoiceProvider? _voiceRef;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voiceRef = context.read<VoiceProvider>();
  }

  @override
  void dispose() {
    if (_voiceCounting) {
      _voiceRef?.stopListening();
    }
    WakelockPlus.disable();
    super.dispose();
  }

  void _handleTap(DhikrProvider provider) {
    provider.increment();
    setState(() => _tapFlash = true);
    Future.delayed(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _tapFlash = false);
    });
  }

  Future<void> _toggleVoiceDhikr(DhikrProvider dhikr) async {
    final voice = context.read<VoiceProvider>();
    if (_voiceCounting) {
      await voice.stopListening();
      if (mounted) setState(() => _voiceCounting = false);
      return;
    }

    final started = await voice.startListening(
      singleShot: false,
      onText: (cumulativeSpoken, _) {
        if (!mounted || !_voiceCounting) return;
        final now = DateTime.now();
        if (now.difference(_lastVoiceCount).inMilliseconds < 950) return;

        final skel = VoiceProvider.normalizeSkeleton(cumulativeSpoken);
        if (skel.length < 4) return;

        final item = dhikr.current;
        bool matched = false;
        if (item.arabic.isEmpty) {
          matched = skel.length >= 6;
        } else {
          final targetSkel = QuranWordAligner.normalizeSkeleton(item.arabic);
          // For long dhikrs/duas, match the closing phrase so it counts on completion
          final probe = targetSkel.length > 14
              ? targetSkel.substring(targetSkel.length - 12)
              : targetSkel;
          matched = QuranWordAligner.alignWordInTail(
                probe,
                skel,
                maxNormCost: 0.30,
              ) !=
              null;
        }

        if (matched) {
          _lastVoiceCount = now;
          voice.resetStream();
          _handleTap(dhikr);
        } else if (skel.length > 120) {
          voice.resetStream();
        }
      },
    );
    if (mounted) {
      setState(() => _voiceCounting = started);
      if (!started && voice.lastError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(voice.lastError!),
              duration: const Duration(seconds: 3)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dhikr = context.watch<DhikrProvider>();
    final item = dhikr.current;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.black1 : AppColors.beigeBg;
    final border = isDark ? Colors.white10 : AppColors.beigeBorder;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    final hasTarget = item.target > 0;
    final progress =
        hasTarget ? (item.count / item.target).clamp(0.0, 1.0) : 0.0;
    final isComplete = hasTarget && item.count >= item.target;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        toolbarHeight: 48,
        backgroundColor: bg,
        foregroundColor: ink,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: ink),
        ),
        title: Text(
          item.title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Undo (-1)',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            onPressed: item.count > 0 ? dhikr.decrement : null,
            icon: Icon(
              Icons.remove_rounded,
              size: 19,
              color: item.count > 0 ? ink : muted.withOpacity(0.28),
            ),
          ),
          IconButton(
            tooltip: 'Dhikr settings',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            onPressed: () => _openDhikrSettings(context, dhikr),
            icon: Icon(
              Icons.tune_rounded,
              size: 19,
              color: ink,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Full-screen blind tap canvas
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _handleTap(dhikr),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (item.arabic.isNotEmpty)
                                  _buildArabicDhikr(
                                    item.arabic,
                                    isDark
                                        ? AppColors.white
                                        : AppColors.beigeInk,
                                    border,
                                  ),
                                if (_showMeaning &&
                                    item.meaning.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  Text(
                                    item.meaning,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.55,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Minimal counter readout with subtle micro-pulse
                      Padding(
                        padding: const EdgeInsets.only(bottom: 24, top: 10),
                        child: AnimatedScale(
                          scale: _tapFlash ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 90),
                          curve: Curves.easeOut,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${item.count}',
                                style: TextStyle(
                                  fontSize: 52,
                                  fontWeight: FontWeight.w300,
                                  letterSpacing: -1.2,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: isComplete
                                      ? (isDark
                                          ? const Color(0xFF8CC4A8)
                                          : const Color(0xFF235C44))
                                      : ink,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => openDhikrFormDialog(
                                  context,
                                  editIndex: dhikr.selectedIndex,
                                ),
                                child: Text(
                                  hasTarget ? ' / ${item.target}' : ' / ∞',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w300,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: muted
                                        .withOpacity(hasTarget ? 0.7 : 0.55),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (hasTarget)
              LinearProgressIndicator(
                value: progress,
                minHeight: 2.2,
                backgroundColor: border.withOpacity(0.5),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isComplete
                      ? (isDark
                          ? const Color(0xFF8CC4A8)
                          : const Color(0xFF235C44))
                      : ink.withOpacity(0.65),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildArabicDhikr(String arabic, Color inkColor, Color dividerColor) {
    if (arabic.contains('—')) {
      final couplets = arabic
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: couplets.map((line) {
          final halves = line.split('—').map((s) => s.trim()).toList();
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              children: [
                Text(
                  halves.first,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: Fonts.scheherazade,
                    fontSize: 23,
                    height: 1.7,
                    color: inkColor,
                  ),
                ),
                if (halves.length > 1)
                  Text(
                    halves[1],
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: Fonts.scheherazade,
                      fontSize: 23,
                      height: 1.7,
                      color: inkColor,
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      );
    }

    if (arabic.contains('\n\n')) {
      final blocks = arabic
          .split('\n\n')
          .map((b) => b.trim())
          .where((b) => b.isNotEmpty)
          .toList();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < blocks.length; i++) ...[
            if (i > 0)
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 36),
                child: Divider(
                  height: 1,
                  thickness: 0.6,
                  color: dividerColor.withOpacity(0.75),
                ),
              ),
            Text(
              blocks[i],
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: Fonts.scheherazade,
                fontSize: 22,
                height: 1.85,
                color: inkColor,
              ),
            ),
          ],
        ],
      );
    }

    if (arabic.length > 80) {
      return Text(
        arabic,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: Fonts.scheherazade,
          fontSize: 24,
          height: 1.85,
          color: inkColor,
        ),
      );
    }

    return Text(
      arabic,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: Fonts.scheherazade,
        fontSize: arabic.length > 36 ? 28 : 34,
        height: 1.8,
        color: inkColor,
      ),
    );
  }

  void _openDhikrSettings(BuildContext context, DhikrProvider dhikr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.black2 : AppColors.beigeBg;
    final cardBg = isDark ? AppColors.black3 : AppColors.beigeSurface;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final border = isDark ? Colors.white12 : AppColors.beigeBorder;
    final item = dhikr.current;
    final voiceReady = context.read<VoiceProvider>().isVoiceReady;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: muted.withOpacity(0.32),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border, width: 0.7),
                      ),
                      child: Column(
                        children: [
                          if (item.meaning.isNotEmpty) ...[
                            InkWell(
                              onTap: () {
                                setState(() => _showMeaning = !_showMeaning);
                                setSheetState(() {});
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 11),
                                child: Row(
                                  children: [
                                    Icon(Icons.translate_rounded,
                                        size: 19, color: muted),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Show meaning',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: Switch.adaptive(
                                        value: _showMeaning,
                                        activeColor: ink,
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Divider(
                                color: border,
                                height: 1,
                                indent: 14,
                                endIndent: 14),
                          ],
                          if (voiceReady) ...[
                            InkWell(
                              onTap: () async {
                                await _toggleVoiceDhikr(dhikr);
                                setSheetState(() {});
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 11),
                                child: Row(
                                  children: [
                                    Icon(
                                      _voiceCounting
                                          ? Icons.mic_rounded
                                          : Icons.mic_none_rounded,
                                      size: 19,
                                      color: _voiceCounting ? ink : muted,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Hands-free voice count',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              color: ink,
                                            ),
                                          ),
                                          Text(
                                            'Counts automatically as you recite',
                                            style: TextStyle(
                                                fontSize: 11.5, color: muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: Switch.adaptive(
                                        value: _voiceCounting,
                                        activeColor: ink,
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Divider(
                                color: border,
                                height: 1,
                                indent: 14,
                                endIndent: 14),
                          ],
                          InkWell(
                            onTap: () {
                              Navigator.pop(ctx);
                              openDhikrFormDialog(
                                context,
                                editIndex: dhikr.selectedIndex,
                              );
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined,
                                      size: 19, color: muted),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Edit dhikr & target',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (item.count > 0) ...[
                            Divider(
                                color: border,
                                height: 1,
                                indent: 14,
                                endIndent: 14),
                            InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _confirmReset(context, dhikr);
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 13),
                                child: Row(
                                  children: [
                                    Icon(Icons.refresh_rounded,
                                        size: 19, color: muted),
                                    const SizedBox(width: 12),
                                    Text(
                                      'Reset count',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmReset(BuildContext context, DhikrProvider dhikr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.black3 : AppColors.beigeSurface,
        title: Text('Reset count?', style: TextStyle(color: ink, fontSize: 16)),
        content: Text(
          'Reset "${dhikr.current.title}" back to 0?',
          style: TextStyle(color: muted, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: muted)),
          ),
          TextButton(
            onPressed: () {
              dhikr.resetCurrent();
              Navigator.pop(ctx);
            },
            child: Text('Reset', style: TextStyle(color: ink)),
          ),
        ],
      ),
    );
  }
}

/// Shared Add / Edit Dhikr dialog
void openDhikrFormDialog(BuildContext context, {int? editIndex}) {
  final dhikr = context.read<DhikrProvider>();
  final isEditing = editIndex != null;
  final existing = isEditing ? dhikr.items[editIndex] : null;

  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final arabicCtrl = TextEditingController(text: existing?.arabic ?? '');
  final meaningCtrl = TextEditingController(text: existing?.meaning ?? '');
  final targetCtrl = TextEditingController(
    text: existing != null ? '${existing.target}' : '33',
  );

  final isDark = Theme.of(context).brightness == Brightness.dark;
  final ink = isDark ? AppColors.white : AppColors.beigeInk;
  final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: isDark ? AppColors.black3 : AppColors.beigeSurface,
      title: Text(
        isEditing ? 'Edit dhikr' : 'Add dhikr',
        style: TextStyle(color: ink, fontSize: 16),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              style: TextStyle(color: ink, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Title',
                labelStyle: TextStyle(color: muted),
              ),
            ),
            TextField(
              controller: arabicCtrl,
              textDirection: TextDirection.rtl,
              maxLines: 3,
              style: TextStyle(
                color: ink,
                fontFamily: Fonts.scheherazade,
                fontSize: 18,
              ),
              decoration: InputDecoration(
                labelText: 'Arabic text (optional)',
                labelStyle: TextStyle(color: muted),
              ),
            ),
            TextField(
              controller: meaningCtrl,
              maxLines: 2,
              style: TextStyle(color: ink, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'Meaning (optional)',
                labelStyle: TextStyle(color: muted),
              ),
            ),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: ink, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Target (0 = open counter)',
                labelStyle: TextStyle(color: muted),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (isEditing && dhikr.items.length > 1)
          TextButton(
            onPressed: () {
              dhikr.deleteDhikr(editIndex);
              Navigator.pop(ctx);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Cancel', style: TextStyle(color: muted)),
        ),
        TextButton(
          onPressed: () {
            final t = titleCtrl.text.trim();
            if (t.isEmpty) return;
            final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
            if (isEditing) {
              dhikr.updateDhikr(
                editIndex,
                title: t,
                arabic: arabicCtrl.text.trim(),
                meaning: meaningCtrl.text.trim(),
                target: target < 0 ? 0 : target,
              );
            } else {
              dhikr.addDhikr(
                title: t,
                arabic: arabicCtrl.text.trim(),
                meaning: meaningCtrl.text.trim(),
                target: target < 0 ? 0 : target,
              );
            }
            Navigator.pop(ctx);
          },
          child: Text('Save', style: TextStyle(color: ink)),
        ),
      ],
    ),
  );
}
