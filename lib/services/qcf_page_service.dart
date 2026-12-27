import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class QcfWordItem {
  final String glyph;
  final String verseKey;
  final String arabic;
  final String meaning;
  final bool isEndMarker;

  const QcfWordItem({
    required this.glyph,
    required this.verseKey,
    this.arabic = '',
    this.meaning = '',
    this.isEndMarker = false,
  });
}

class QcfLineData {
  final int lineNumber;
  final List<String> words;
  final List<QcfWordItem> wordItems;
  final int? startingSurahId;

  const QcfLineData({
    required this.lineNumber,
    required this.words,
    this.wordItems = const [],
    this.startingSurahId,
  });
}

class QcfPageData {
  final int pageNumber;
  final String fontFamily;
  final List<QcfLineData> lines;
  final Map<String, List<String>> verseWords;

  const QcfPageData({
    required this.pageNumber,
    required this.fontFamily,
    required this.lines,
    this.verseWords = const {},
  });
}

class QcfPageService {
  QcfPageService._();

  // Persistent HTTP client for TLS/keep-alive connection reuse across pages
  static final http.Client _http = http.Client();
  static final Map<int, QcfPageData> _memoryCache = {};
  static final Map<int, Future<QcfPageData>> _inFlight = {};
  static final Set<int> _loadedFonts = {};
  static Directory? _supportDir;
  static bool _cleanedLegacyBox = false;
  static Timer? _preloadTimer;
  static int _preloadToken = 0;

  static String fontFamilyForPage(int page) => 'QCF_P$page';

  static Future<Directory> _getSupportDir() async {
    _supportDir ??= await getApplicationSupportDirectory();
    return _supportDir!;
  }

  /// One-time cleanup: purge any legacy bloated `qcf_page_v2_*` entries from GetStorage
  static Future<void> _purgeLegacyGetStorageCache() async {
    if (_cleanedLegacyBox) return;
    _cleanedLegacyBox = true;
    try {
      final box = GetStorage('FabrikodQuran');
      final keys = box.getKeys<Iterable<String>>().toList();
      bool removedAny = false;
      for (final k in keys) {
        if (k.startsWith('qcf_page_v2_')) {
          await box.remove(k);
          removedAny = true;
        }
      }
      if (removedAny) {
        await box.save();
      }
    } catch (_) {}
  }

  static QcfPageData? getCachedPage(int page) => _memoryCache[page];

  static Future<QcfPageData> loadPage(int page) {
    if (_memoryCache.containsKey(page)) {
      return Future.value(_memoryCache[page]!);
    }
    if (_inFlight.containsKey(page)) {
      return _inFlight[page]!;
    }
    final future = _fetchAndCache(page);
    _inFlight[page] = future;
    future.whenComplete(() => _inFlight.remove(page));
    return future;
  }

  /// Debounced, sequential neighbor preloading: waits until scrolling settles
  /// so FontLoader.load() and json.decode() never stall active swipe frames.
  static void preloadNeighbors(int page) {
    _preloadTimer?.cancel();
    final token = ++_preloadToken;
    _preloadTimer = Timer(const Duration(milliseconds: 350), () async {
      for (final p in [page + 1, page - 1, page + 2]) {
        if (token != _preloadToken) return;
        if (p >= 1 &&
            p <= 604 &&
            !_memoryCache.containsKey(p) &&
            !_inFlight.containsKey(p)) {
          try {
            await loadPage(p);
          } catch (_) {}
          // Yield a frame between pages so UI stays 60/120fps
          await Future.delayed(const Duration(milliseconds: 40));
        }
      }
    });
  }

  static Future<int> cachedPagesCount() async {
    await _purgeLegacyGetStorageCache();
    if (kIsWeb) {
      return _memoryCache.length;
    }
    final dir = await _getSupportDir();
    final fontDir = Directory('${dir.path}/qcf_fonts');
    final pageDir = Directory('${dir.path}/qcf_pages_v3');
    if (!await fontDir.exists() || !await pageDir.exists()) return 0;

    final fontFiles = <String>{};
    await for (final entity in fontDir.list(followLinks: false)) {
      if (entity is File) {
        fontFiles.add(entity.uri.pathSegments.last);
      }
    }
    int count = 0;
    await for (final entity in pageDir.list(followLinks: false)) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (name.startsWith('p') && name.endsWith('.json')) {
          final ttfName = '${name.substring(0, name.length - 5)}.ttf';
          if (fontFiles.contains(ttfName)) count++;
        }
      }
    }
    return count;
  }

  /// Downloads and caches all 604 Mushaf pages (compact JSON w/ word meanings + TTF fonts)
  static Future<int> downloadAllPages({
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    await _purgeLegacyGetStorageCache();
    const total = 604;
    int done = 0;
    Directory? fontDir;
    Directory? pageDir;
    if (!kIsWeb) {
      final dir = await _getSupportDir();
      fontDir = Directory('${dir.path}/qcf_fonts');
      pageDir = Directory('${dir.path}/qcf_pages_v3');
      await Future.wait([
        fontDir.create(recursive: true),
        pageDir.create(recursive: true),
      ]);
    }

    const batchSize = 12;
    for (int start = 1; start <= total; start += batchSize) {
      if (isCancelled != null && isCancelled()) break;
      final end = (start + batchSize - 1).clamp(1, total);
      final futures = <Future<void>>[];
      for (int p = start; p <= end; p++) {
        futures.add(() async {
          try {
            if (pageDir != null) {
              final pf = File('${pageDir.path}/p$p.json');
              if (!await pf.exists()) {
                await _loadPageContent(p);
              }
            } else if (!_memoryCache.containsKey(p)) {
              await _loadPageContent(p);
            }
            if (fontDir != null) {
              final f = File('${fontDir.path}/p$p.ttf');
              if (!await f.exists()) {
                final bytes = await _downloadFontBytes(p);
                await f.writeAsBytes(bytes, flush: false);
              }
            }
          } catch (_) {
          } finally {
            done++;
            onProgress?.call(done, total);
          }
        }());
      }
      await Future.wait(futures);
    }
    return cachedPagesCount();
  }

  static Future<QcfPageData> _fetchAndCache(int page) async {
    _purgeLegacyGetStorageCache();
    final results = await Future.wait([
      _loadFont(page),
      _loadPageContent(page),
    ]);
    final parsed = results[1] as _ParsedQcfPage;
    final data = QcfPageData(
      pageNumber: page,
      fontFamily: fontFamilyForPage(page),
      lines: parsed.lines,
      verseWords: parsed.verseWords,
    );
    _memoryCache[page] = data;
    return data;
  }

  static Future<void> _loadFont(int page) async {
    if (_loadedFonts.contains(page)) return;
    final family = fontFamilyForPage(page);
    Uint8List bytes;

    if (!kIsWeb) {
      final dir = await _getSupportDir();
      final file = File('${dir.path}/qcf_fonts/p$page.ttf');
      if (await file.exists()) {
        bytes = await file.readAsBytes();
      } else {
        bytes = await _downloadFontBytes(page);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: false);
      }
    } else {
      bytes = await _downloadFontBytes(page);
    }

    final loader = FontLoader(family);
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    _loadedFonts.add(page);
  }

  static Future<Uint8List> _downloadFontBytes(int page) async {
    final url = Uri.parse(
      'https://verses.quran.foundation/fonts/quran/hafs/v2/ttf/p$page.ttf',
    );
    final res = await _http.get(url);
    if (res.statusCode != 200) {
      throw Exception('Failed to load QCF font for page $page (${res.statusCode})');
    }
    return res.bodyBytes;
  }

  static Future<_ParsedQcfPage> _loadPageContent(int page) async {
    File? compactFile;
    if (!kIsWeb) {
      final dir = await _getSupportDir();
      compactFile = File('${dir.path}/qcf_pages_v3/p$page.json');
      if (await compactFile.exists()) {
        try {
          final raw = await compactFile.readAsString();
          return _decodeCompactPage(json.decode(raw) as Map<String, dynamic>);
        } catch (_) {}
      }
    }

    final url = Uri.parse(
      'https://api.quran.com/api/v4/verses/by_page/$page'
      '?words=true&word_fields=code_v2,line_number,page_number,text_uthmani&per_page=50',
    );
    final res = await _http.get(url);
    if (res.statusCode != 200) {
      throw Exception('Failed to load Quran page $page (${res.statusCode})');
    }
    final jsonMap = json.decode(res.body) as Map<String, dynamic>;
    final parsed = _parseApiResponse(jsonMap);

    if (compactFile != null) {
      await compactFile.parent.create(recursive: true);
      await compactFile.writeAsString(_encodeCompactPage(parsed), flush: false);
    }
    return parsed;
  }

  static _ParsedQcfPage _parseApiResponse(Map<String, dynamic> jsonMap) {
    final verses = (jsonMap['verses'] as List?) ?? [];
    final Map<int, List<String>> lineGlyphs = {};
    final Map<int, List<QcfWordItem>> lineItems = {};
    final Map<int, int> lineStartingSurah = {};
    final Map<String, List<String>> verseWords = {};

    for (final v in verses) {
      final verseKey = (v['verse_key'] as String?) ?? '';
      final parts = verseKey.split(':');
      final surahId = parts.length == 2 ? int.tryParse(parts[0]) : null;
      final verseNum = parts.length == 2 ? int.tryParse(parts[1]) : null;
      final words = (v['words'] as List?) ?? [];
      bool markedStart = false;

      for (final w in words) {
        final ln = (w['line_number'] as num?)?.toInt();
        final glyph = (w['code_v2'] as String?) ?? '';
        if (ln == null || glyph.isEmpty) continue;

        final charType = (w['char_type_name'] as String?) ?? 'word';
        final isEnd = charType == 'end';
        final arabic = (w['text_uthmani'] as String?) ?? '';
        final transMap = w['translation'];
        final meaning = (transMap is Map && transMap['text'] is String)
            ? (transMap['text'] as String).trim()
            : '';

        lineGlyphs.putIfAbsent(ln, () => []).add(glyph);
        lineItems.putIfAbsent(ln, () => []).add(QcfWordItem(
              glyph: glyph,
              verseKey: verseKey,
              arabic: arabic,
              meaning: meaning,
              isEndMarker: isEnd,
            ));

        if (verseKey.isNotEmpty) {
          verseWords.putIfAbsent(verseKey, () => []).add(glyph);
        }
        if (verseNum == 1 && surahId != null && !markedStart) {
          lineStartingSurah.putIfAbsent(ln, () => surahId);
          markedStart = true;
        }
      }
    }

    final sortedLineNums = lineGlyphs.keys.toList()..sort();
    final lines = sortedLineNums
        .map(
          (ln) => QcfLineData(
            lineNumber: ln,
            words: lineGlyphs[ln]!,
            wordItems: lineItems[ln] ?? const [],
            startingSurahId: lineStartingSurah[ln],
          ),
        )
        .toList();
    return _ParsedQcfPage(lines: lines, verseWords: verseWords);
  }

  static String _encodeCompactPage(_ParsedQcfPage parsed) {
    final map = <String, dynamic>{
      'l': parsed.lines
          .map((e) => <String, dynamic>{
                'n': e.lineNumber,
                'w': e.words,
                'm': e.wordItems
                    .map((wi) => [
                          wi.verseKey,
                          wi.arabic,
                          wi.meaning,
                          wi.isEndMarker ? 1 : 0,
                        ])
                    .toList(),
                if (e.startingSurahId != null) 's': e.startingSurahId,
              })
          .toList(),
      'v': parsed.verseWords,
    };
    return json.encode(map);
  }

  static _ParsedQcfPage _decodeCompactPage(Map<String, dynamic> map) {
    final rawLines = (map['l'] as List?) ?? const [];
    final lines = rawLines.map((e) {
      final m = e as Map<String, dynamic>;
      final glyphs = (m['w'] as List).cast<String>();
      final rawMeta = (m['m'] as List?) ?? const [];
      final items = <QcfWordItem>[];
      for (int i = 0; i < glyphs.length; i++) {
        if (i < rawMeta.length && rawMeta[i] is List) {
          final row = rawMeta[i] as List;
          items.add(QcfWordItem(
            glyph: glyphs[i],
            verseKey: row.isNotEmpty ? (row[0] as String? ?? '') : '',
            arabic: row.length > 1 ? (row[1] as String? ?? '') : '',
            meaning: row.length > 2 ? (row[2] as String? ?? '') : '',
            isEndMarker: row.length > 3 && row[3] == 1,
          ));
        } else {
          items.add(QcfWordItem(glyph: glyphs[i], verseKey: ''));
        }
      }
      return QcfLineData(
        lineNumber: (m['n'] as num).toInt(),
        words: glyphs,
        wordItems: items,
        startingSurahId: (m['s'] as num?)?.toInt(),
      );
    }).toList();

    final rawVerses = (map['v'] as Map<String, dynamic>?) ?? const {};
    final verseWords = <String, List<String>>{};
    rawVerses.forEach((k, v) {
      verseWords[k] = (v as List).cast<String>();
    });

    return _ParsedQcfPage(lines: lines, verseWords: verseWords);
  }
}

class _ParsedQcfPage {
  final List<QcfLineData> lines;
  final Map<String, List<String>> verseWords;

  const _ParsedQcfPage({required this.lines, required this.verseWords});
}
