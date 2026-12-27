import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../models/mushaf_backgrund_model.dart';
import '../../providers/quran_provider.dart';
import '../../providers/surah_details_provider.dart';
import '../../providers/voice_provider.dart';
import '../../services/qcf_page_service.dart';
import '../../services/quran_word_aligner.dart';
import '../../widgets/quran/qcf_mushaf_page_widget.dart';

class ReadingScreen extends StatefulWidget {
  const ReadingScreen({Key? key}) : super(key: key);

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  static const double _minZoom = 1.0;
  static const double _maxZoom = 2.2;

  late final PageController _pageController;
  final Map<int, Offset> _activePointers = {};
  final Map<int, DateTime> _pointerTimes = {};

  double _livePinchFactor = 1.0;
  double? _initialPinchDistance;
  bool _isPinching = false;

  // Word-by-word voice tracker state (controlled from Reader Settings)
  bool _isVoiceLoopRunning = false;
  int _trackedPage = -1;
  int _trackedWordIndex = -1;
  int _consumedSkelLen = 0;
  int _cachedWordsPage = -1;
  List<String> _cachedWordCores = const [];
  List<bool> _cachedIsEndMarker = const [];
  DateTime _lastAutoTurn = DateTime.fromMillisecondsSinceEpoch(0);
  VoiceProvider? _voiceRef;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    final startPage =
        context.read<SurahDetailsProvider>().readingSettings.mushafPageNumber;
    _trackedPage = startPage;
    _pageController = PageController(
      initialPage: (startPage - 1).clamp(0, 603),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final voice = context.watch<VoiceProvider>();
    _voiceRef = voice;
    final wantFollow = voice.readerFollowEnabled;
    if (wantFollow && !_isVoiceLoopRunning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startVoiceFollow();
      });
    } else if (!wantFollow && _isVoiceLoopRunning) {
      _stopVoiceFollow();
    }
  }

  @override
  void dispose() {
    if (_isVoiceLoopRunning) {
      _voiceRef?.stopListening();
    }
    WakelockPlus.disable();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _startVoiceFollow() async {
    if (_isVoiceLoopRunning) return;
    final voice = context.read<VoiceProvider>();
    _isVoiceLoopRunning = true;
    _consumedSkelLen = 0;
    final started = await voice.startListening(
      singleShot: false,
      onText: (cumulativeSpoken, _) {
        if (!mounted || !_isVoiceLoopRunning) return;
        _matchSpokenStream(cumulativeSpoken);
      },
    );
    if (!started && mounted) {
      _isVoiceLoopRunning = false;
      voice.setReaderFollowEnabled(false);
      if (voice.lastError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(voice.lastError!),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _stopVoiceFollow() async {
    _isVoiceLoopRunning = false;
    _consumedSkelLen = 0;
    await _voiceRef?.stopListening();
    if (mounted) {
      setState(() => _trackedWordIndex = -1);
    }
  }

  Future<void> _ensurePageWordsCached(int page) async {
    if (_cachedWordsPage == page && _cachedWordCores.isNotEmpty) return;
    try {
      final pageData = await QcfPageService.loadPage(page);
      final cores = <String>[];
      final ends = <bool>[];
      for (final line in pageData.lines) {
        for (final item in line.wordItems) {
          ends.add(item.isEndMarker || item.arabic.isEmpty);
          cores.add(
            (item.isEndMarker || item.arabic.isEmpty)
                ? ''
                : VoiceProvider.normalizeWordCore(item.arabic),
          );
        }
      }
      _cachedWordsPage = page;
      _cachedWordCores = cores;
      _cachedIsEndMarker = ends;
    } catch (_) {}
  }

  Future<void> _matchSpokenStream(String cumulativeSpoken) async {
    final fullSkel = VoiceProvider.normalizeSkeleton(cumulativeSpoken);
    if (fullSkel.length <= _consumedSkelLen + 1) return;

    final currentPage =
        context.read<SurahDetailsProvider>().readingSettings.mushafPageNumber;
    if (_trackedPage != currentPage) {
      _trackedPage = currentPage;
      _trackedWordIndex = -1;
      _consumedSkelLen = 0;
    }

    await _ensurePageWordsCached(currentPage);
    if (_cachedWordCores.isEmpty) return;

    // Tajwid-aware bounded local aligner (preserves tail words, recovers from missed words)
    final res = QuranWordAligner.advanceTracker(
      fullSkel: fullSkel,
      wordCores: _cachedWordCores,
      isEndMarker: _cachedIsEndMarker,
      currentTrackedIndex: _trackedWordIndex,
      currentConsumedLen: _consumedSkelLen,
    );
    _consumedSkelLen = res.consumedLen;
    final curMatch = res.trackedIndex;

    if (curMatch > _trackedWordIndex && mounted) {
      setState(() {
        _trackedWordIndex = curMatch;
      });

      // Keep CTC stream bounded so long sessions stay ultra-fast
      if (fullSkel.length > 160) {
        _voiceRef?.resetStream();
        _consumedSkelLen = 0;
      }

      // Auto-turn page ONLY after the final non-marker word on the page is recited
      int lastRealWordIdx = _cachedIsEndMarker.length - 1;
      while (lastRealWordIdx > 0 && _cachedIsEndMarker[lastRealWordIdx]) {
        lastRealWordIdx--;
      }
      final now = DateTime.now();
      if (curMatch >= lastRealWordIdx &&
          currentPage < 604 &&
          now.difference(_lastAutoTurn).inSeconds >= 3) {
        _lastAutoTurn = now;
        final pageToLeave = currentPage;
        Future.delayed(const Duration(milliseconds: 280), () {
          if (!mounted || !_isVoiceLoopRunning) return;
          if (_trackedPage != pageToLeave) return;
          HapticFeedback.lightImpact();
          _voiceRef?.resetStream();
          _consumedSkelLen = 0;
          _pageController.nextPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        });
      }
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    // Purge stale pointers (e.g. cancelled by Android edge back-gesture) so PageView never locks
    final now = DateTime.now();
    _pointerTimes.removeWhere((id, ts) {
      final stale = now.difference(ts).inSeconds >= 2;
      if (stale) _activePointers.remove(id);
      return stale;
    });

    _activePointers[event.pointer] = event.position;
    _pointerTimes[event.pointer] = now;
    if (_activePointers.length == 2) {
      final pts = _activePointers.values.toList();
      final dist = (pts[0] - pts[1]).distance;
      if (dist > 24) {
        _initialPinchDistance = dist;
        _livePinchFactor = 1.0;
      }
    }
  }

  void _handlePointerMove(PointerMoveEvent event, double currentZoom) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.position;
    _pointerTimes[event.pointer] = DateTime.now();
    if (_activePointers.length == 2 &&
        _initialPinchDistance != null &&
        _initialPinchDistance! > 24) {
      final pts = _activePointers.values.toList();
      final currentDist = (pts[0] - pts[1]).distance;
      // Only lock horizontal PageView scroll once fingers clearly pinch/spread (>12px)
      if (!_isPinching && (currentDist - _initialPinchDistance!).abs() > 12) {
        setState(() => _isPinching = true);
      }
      if (_isPinching) {
        final rawRatio = currentDist / _initialPinchDistance!;
        final clampedTarget =
            (currentZoom * rawRatio).clamp(_minZoom, _maxZoom);
        final clampedFactor = clampedTarget / currentZoom;
        if ((clampedFactor - _livePinchFactor).abs() > 0.005) {
          setState(() {
            _livePinchFactor = clampedFactor;
          });
        }
      }
    }
  }

  void _handlePointerEnd(int pointerId, double currentZoom) {
    _activePointers.remove(pointerId);
    _pointerTimes.remove(pointerId);
    if (_activePointers.length < 2) {
      _initialPinchDistance = null;
      if (_isPinching) {
        final nextZoom =
            (currentZoom * _livePinchFactor).clamp(_minZoom, _maxZoom);
        setState(() {
          _livePinchFactor = 1.0;
          _isPinching = false;
        });
        context.read<QuranProvider>().setMushafZoom(nextZoom);
      }
    }
  }

  void _handlePointerSignal(PointerSignalEvent event, double currentZoom) {
    if (event is PointerScrollEvent &&
        HardwareKeyboard.instance.isControlPressed) {
      final delta = event.scrollDelta.dy > 0 ? -0.12 : 0.12;
      context.read<QuranProvider>().setMushafZoom(currentZoom + delta);
    }
  }

  void _resetZoom() {
    setState(() {
      _livePinchFactor = 1.0;
    });
    context.read<QuranProvider>().setMushafZoom(1.0);
  }

  @override
  Widget build(BuildContext context) {
    final pageTheme = context.select<QuranProvider, SurahDetailsPageThemeModel>(
      (p) => p.surahDetailsPageThemeColor,
    );
    final zoom = context.select<QuranProvider, double>((p) => p.mushafZoom);
    final readerFollowEnabled = context.select<VoiceProvider, bool>(
      (p) => p.readerFollowEnabled,
    );
    final hifzRevealEnabled = context.select<VoiceProvider, bool>(
      (p) => p.hifzRevealEnabled,
    );
    final detailsProvider = context.read<SurahDetailsProvider>();
    final isZoomed = zoom > 1.01;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: (e) => _handlePointerMove(e, zoom),
        onPointerUp: (e) => _handlePointerEnd(e.pointer, zoom),
        onPointerCancel: (e) => _handlePointerEnd(e.pointer, zoom),
        onPointerSignal: (e) => _handlePointerSignal(e, zoom),
        child: Stack(
          children: [
            ClipRect(
              child: PageView.builder(
                controller: _pageController,
                reverse: true,
                allowImplicitScrolling: true,
                physics: _isPinching
                    ? const NeverScrollableScrollPhysics()
                    : const _MushafPageScrollPhysics(),
                itemCount: 604,
              onPageChanged: (index) {
                final nextPage = index + 1;
                if (_trackedPage != nextPage) {
                  _trackedPage = nextPage;
                  _consumedSkelLen = 0;
                  if (_isVoiceLoopRunning) {
                    _voiceRef?.resetStream();
                    setState(() => _trackedWordIndex = -1);
                  } else {
                    _trackedWordIndex = -1;
                  }
                }
                detailsProvider.onMushafPageChanged(nextPage);
              },
              itemBuilder: (context, index) {
                final pageNumber = index + 1;
                final activeIdx = (readerFollowEnabled &&
                        pageNumber == _trackedPage)
                    ? _trackedWordIndex
                    : -1;
                return QcfMushafPageWidget(
                  pageNumber: pageNumber,
                  pageTheme: pageTheme,
                  zoom: zoom,
                  livePinchFactor: _livePinchFactor,
                  isPinching: _isPinching,
                  trackedWordIndex: activeIdx,
                  hideUpcomingWords:
                      hifzRevealEnabled && pageNumber == _trackedPage,
                  onLongPressWord: readerFollowEnabled
                      ? (wordIdx) {
                          HapticFeedback.selectionClick();
                          _voiceRef?.resetStream();
                          _consumedSkelLen = 0;
                          setState(() {
                            _trackedPage = pageNumber;
                            _trackedWordIndex = wordIdx;
                          });
                        }
                      : null,
                );
              },
            ),
            ),
            if (isZoomed)
              Positioned(
                right: 16,
                bottom: 14,
                child: GestureDetector(
                  onTap: _resetZoom,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: pageTheme.backgroundColor.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: pageTheme.textColor.withOpacity(0.16),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(zoom * _livePinchFactor).toStringAsFixed(1)}×',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: pageTheme.textColor.withOpacity(0.8),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.close_fullscreen_rounded,
                          size: 13,
                          color: pageTheme.textColor.withOpacity(0.65),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
        ),
      ),
    );
  }
}

/// Responsive Mushaf page physics: lower fling threshold so a normal thumb flick
/// turns the page cleanly without requiring a heavy edge-to-edge swipe.
class _MushafPageScrollPhysics extends PageScrollPhysics {
  const _MushafPageScrollPhysics({ScrollPhysics? parent})
      : super(parent: parent);

  @override
  _MushafPageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _MushafPageScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double get minFlingVelocity => 115.0;

  @override
  SpringDescription get spring => const SpringDescription(
        mass: 0.6,
        stiffness: 220.0,
        damping: 26.0,
      );
}
