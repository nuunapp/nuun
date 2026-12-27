import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../providers/app_settings_provider.dart';
import '../providers/quran_provider.dart';
import '../providers/update_provider.dart';
import '../providers/voice_provider.dart';
import '../services/qcf_page_service.dart';
import '../widgets/app_bars/primary_app_bar.dart';
import 'bookmark_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _cachedPages = 0;
  bool _downloading = false;
  bool _cancelled = false;
  int _downloadDone = 0;

  @override
  void initState() {
    super.initState();
    _refreshCachedCount();
  }

  Future<void> _refreshCachedCount() async {
    final c = await QcfPageService.cachedPagesCount();
    if (mounted) setState(() => _cachedPages = c);
  }

  Future<void> _startOfflineDownload() async {
    setState(() {
      _downloading = true;
      _cancelled = false;
      _downloadDone = _cachedPages;
    });
    final totalCached = await QcfPageService.downloadAllPages(
      onProgress: (done, total) {
        if (mounted) setState(() => _downloadDone = done);
      },
      isCancelled: () => _cancelled,
    );
    if (mounted) {
      setState(() {
        _downloading = false;
        _cachedPages = totalCached;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appSettings = context.watch<AppSettingsProvider>();
    final isDark = appSettings.appThemeMode == EThemeModes.dark;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final border = isDark ? Colors.white10 : AppColors.beigeBorder;

    void toggleDarkMode() {
      final next = isDark ? EThemeModes.light : EThemeModes.dark;
      appSettings.changeAppTheme(next);
      context
          .read<QuranProvider>()
          .changeSurahDetailsPageTheme(next == EThemeModes.dark ? 3 : 0);
    }

    final offlineSubtitle = _downloading
        ? 'Downloading $_downloadDone / 604 pages...'
        : (_cachedPages >= 604
            ? 'All 604 pages ready offline'
            : '$_cachedPages / 604 pages cached');

    return Scaffold(
      appBar: const PrimaryAppBar(title: 'Nūn'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                _settingRow(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Bookmarks',
                  ink: ink,
                  muted: muted,
                  border: border,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: muted,
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BookmarkScreen()),
                    );
                  },
                ),
                _settingRow(
                  icon: isDark
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined,
                  title: 'Dark mode',
                  ink: ink,
                  muted: muted,
                  border: border,
                  trailing: IgnorePointer(
                    child: Switch.adaptive(
                      value: isDark,
                      activeColor: ink,
                      onChanged: (_) {},
                    ),
                  ),
                  onTap: toggleDarkMode,
                ),
                _settingRow(
                  icon: _cachedPages >= 604
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_download_outlined,
                  title: 'Offline Mushaf',
                  subtitle: offlineSubtitle,
                  ink: ink,
                  muted: muted,
                  border: border,
                  trailing: _downloading
                      ? TextButton(
                          onPressed: () => setState(() => _cancelled = true),
                          child: Text('Stop', style: TextStyle(color: muted)),
                        )
                      : (_cachedPages >= 604
                          ? Icon(Icons.check_rounded, size: 20, color: muted)
                          : TextButton(
                              onPressed: _startOfflineDownload,
                              child:
                                  Text('Download', style: TextStyle(color: ink)),
                            )),
                  onTap: _downloading || _cachedPages >= 604
                      ? () {}
                      : _startOfflineDownload,
                ),
                if (_downloading)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 8),
                    child: LinearProgressIndicator(
                      value: (_downloadDone / 604).clamp(0.0, 1.0),
                      minHeight: 2.2,
                      backgroundColor: border,
                      valueColor: AlwaysStoppedAnimation<Color>(ink),
                    ),
                  ),
                _buildVoiceSettingSection(context, ink, muted, border),
                if (!kIsWeb) _buildUpdateSettingRow(context, ink, muted, border),
                _settingRow(
                  icon: Icons.help_outline_rounded,
                  title: 'How to use',
                  ink: ink,
                  muted: muted,
                  border: border,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: muted,
                  ),
                  onTap: () => _showHowToUseSheet(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdateSettingRow(
    BuildContext context,
    Color ink,
    Color muted,
    Color border,
  ) {
    final upd = context.watch<UpdateProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentDark : AppColors.accentLight;

    final String subtitle;
    if (upd.isDownloading) {
      subtitle = 'Downloading… ${(upd.progress * 100).round()}%';
    } else if (upd.hasUpdate) {
      subtitle = 'v${upd.latestVersion} available (installed v${upd.currentVersion})';
    } else if (upd.isChecking) {
      subtitle = 'Checking…';
    } else if (upd.statusMessage != null) {
      subtitle = upd.statusMessage!;
    } else {
      subtitle = 'v${upd.currentVersion} · Tap to check';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _settingRow(
          icon: upd.hasUpdate
              ? Icons.system_update_outlined
              : Icons.check_circle_outline_rounded,
          title: upd.hasUpdate ? 'Update available' : 'App version',
          subtitle: subtitle,
          ink: ink,
          muted: muted,
          border: border,
          trailing: upd.isDownloading
              ? TextButton(
                  onPressed: upd.cancelDownload,
                  child: Text('Cancel', style: TextStyle(color: muted)),
                )
              : upd.hasUpdate
                  ? TextButton(
                      onPressed: upd.downloadAndInstall,
                      child: Text(
                        'Install',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : Icon(Icons.refresh_rounded, size: 18, color: muted),
          onTap: upd.isDownloading
              ? () {}
              : (upd.hasUpdate
                  ? upd.downloadAndInstall
                  : () => upd.checkForUpdate(silent: false)),
        ),
        if (upd.isDownloading)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: LinearProgressIndicator(
              value: upd.progress,
              minHeight: 2.2,
              backgroundColor: border,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
      ],
    );
  }

  void _showHowToUseSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.black3 : AppColors.beigeSurface;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    const items = <List<String>>[
      [
        'Reading',
        'Tap any word to see its meaning, the ayah translation, and play its audio. Pinch with two fingers to zoom. Use the top bar to switch between Quran pages and Translation view, or open page settings.',
      ],
      [
        'Khatm & Resume',
        'Tap the Khatm card at the top of the Quran tab to continue from your place. Hold (long-press) it to set a page number manually. When you reopen the app, it returns to the last page or tab you left open.',
      ],
      [
        'Search & Voice-to-Ayah',
        'Type a surah name to find it, or switch to Ayah to search Arabic or English text. You can also jump straight to a verse using surah:ayah (for example, 2:255 for Surah 2, Ayah 255). With Voice on, tap the mic icon in Search and recite an ayah to see its meaning, then tap the card to open it in Translation view.',
      ],
      [
        'Dhikr & Duas',
        'Pick any item and tap anywhere on the screen to count. Hold an item in the list to edit its text or target count. Inside a counter, tap the settings icon at the top right to show the meaning, turn on voice counting, edit, or reset.',
      ],
      [
        'Qibla',
        'Hold your phone flat and turn slowly until the compass locks on. If the direction feels off, move your phone in a figure-8 to calibrate it.',
      ],
      [
        'Voice (optional, off by default)',
        'Voice works offline after a one-time download in Settings. Once downloaded, turn Voice on here, then switch on only what you want: Word tracker and Hide next words (with automatic page turning) inside page settings, Voice counting inside Dhikr settings, and the mic icon in Search. While tracking, hold any word on a page to jump to it.',
      ],
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: bg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 16),
                Text(
                  'How to use',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 14),
                for (final entry in items) ...[
                  Text(
                    entry[0],
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry[1],
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceSettingSection(
    BuildContext context,
    Color ink,
    Color muted,
    Color border,
  ) {
    final voice = context.watch<VoiceProvider>();
    final String subtitle;
    if (voice.isDownloading) {
      subtitle =
          'Downloading ${(voice.downloadProgress * 100).round()}% · 69 MB';
    } else if (voice.isDownloaded) {
      subtitle = voice.isEnabled
          ? 'Active · Streaming Quran Zipformer'
          : 'Downloaded (69 MB) · Off';
    } else {
      subtitle = voice.lastError ?? 'Offline streaming Quran model · 69 MB';
    }

    return Column(
      children: [
        _settingRow(
          icon: Icons.mic_none_rounded,
          title: 'Voice (Optional)',
          subtitle: subtitle,
          ink: ink,
          muted: muted,
          border: border,
          trailing: voice.isDownloading
              ? TextButton(
                  onPressed: voice.cancelDownload,
                  child: Text('Stop', style: TextStyle(color: muted)),
                )
              : (voice.isDownloaded
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: voice.deleteModel,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                          ),
                          child: Text('Delete',
                              style: TextStyle(fontSize: 12.5, color: muted)),
                        ),
                        IgnorePointer(
                          child: Switch.adaptive(
                            value: voice.isEnabled,
                            activeColor: ink,
                            onChanged: (_) {},
                          ),
                        ),
                      ],
                    )
                  : TextButton(
                      onPressed: voice.downloadModel,
                      child: Text('Download', style: TextStyle(color: ink)),
                    )),
          onTap: voice.isDownloading
              ? () {}
              : (voice.isDownloaded
                  ? () => voice.setEnabled(!voice.isEnabled)
                  : voice.downloadModel),
        ),
        if (voice.isDownloading)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: LinearProgressIndicator(
              value: voice.downloadProgress.clamp(0.0, 1.0),
              minHeight: 2.2,
              backgroundColor: border,
              valueColor: AlwaysStoppedAnimation<Color>(ink),
            ),
          ),
      ],
    );
  }

  Widget _settingRow({
    required IconData icon,
    required String title,
    String? subtitle,
    required Color ink,
    required Color muted,
    required Color border,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      hoverColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: border.withOpacity(0.75), width: 0.7),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: muted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ],
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}
