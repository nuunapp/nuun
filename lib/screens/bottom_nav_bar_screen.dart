import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/screens/settings_screen.dart';

import '../constants/colors.dart';
import '../constants/enums.dart';
import '../constants/images.dart';
import '../database/local_db.dart';
import '../managers/surah_detail_navigation_manager.dart';
import '../providers/dhikr_provider.dart';
import '../providers/home_provider.dart';
import '../providers/more_provider.dart';
import '../providers/player_provider.dart';
import '../providers/quran_provider.dart';
import '../providers/search_provider.dart';
import '../providers/update_provider.dart';
import '../widgets/bars/play_bar.dart';
import '../widgets/cards/slidable_verse_card/slidable_provider.dart';
import 'dhikr_screen.dart';
import 'home_screen.dart';
import 'qibla_screen.dart';

class BottomNavBarScreen extends StatefulWidget {
  const BottomNavBarScreen({Key? key}) : super(key: key);

  @override
  State<BottomNavBarScreen> createState() => _BottomNavBarScreenState();
}

class _BottomNavBarScreenState extends State<BottomNavBarScreen> {
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = LocalDb.getLastTabIndex.clamp(0, 3);
    context.read<PlayerProvider>().createAudioHandler(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreLastRoute());
  }

  Future<void> _restoreLastRoute() async {
    if (!mounted) return;
    final route = LocalDb.getLastRoute;
    if (route == null) return;

    final type = route['type'] as String?;
    if (type == 'dhikr') {
      final idx = (route['index'] as num?)?.toInt() ?? 0;
      final dhikr = context.read<DhikrProvider>();
      if (dhikr.items.isNotEmpty) {
        dhikr.select(idx.clamp(0, dhikr.items.length - 1));
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DhikrCounterScreen()),
        );
        LocalDb.setLastRoute(null);
      }
    } else if (type == 'surah') {
      // Wait briefly if Quran surahs are still loading on cold start
      final quran = context.read<QuranProvider>();
      for (int tries = 0; tries < 25 && quran.surahs.isEmpty; tries++) {
        await Future.delayed(const Duration(milliseconds: 40));
        if (!mounted) return;
      }
      if (!mounted || quran.surahs.isEmpty) return;

      final surahId = (route['surahId'] as num?)?.toInt() ?? 1;
      final page = (route['page'] as num?)?.toInt() ?? 1;
      final verseId = (route['verseId'] as num?)?.toInt() ?? 1;
      final qTypeIdx = (route['quranType'] as num?)?.toInt() ?? EQuranType.reading.index;
      final isKhatm = route['isKhatm'] == true;

      if (qTypeIdx == EQuranType.translation.index) {
        await SurahDetailNavigationManager.goToTranslation(
          context,
          surahId,
          verseId: verseId,
        );
      } else {
        await SurahDetailNavigationManager.goToMushaf(
          context,
          page,
          surahId: surahId,
          isKhatmSession: isKhatm,
        );
      }
    }
  }

  void changeIndex(int index) {
    setState(() => currentIndex = index);
    LocalDb.setLastTabIndex(index);
    LocalDb.setLastRoute(null);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
            create: (_) => HomeProvider(context), lazy: false),
        ChangeNotifierProvider(create: (_) => MoreProvider(context)),
        ChangeNotifierProvider(create: (_) => SearchProvider(context)),
        ChangeNotifierProvider(create: (_) => SlidableProvider(context)),
      ],
      child: Scaffold(
        body: buildBody,
        bottomNavigationBar: buildBottomNavigationBar,
      ),
    );
  }

  Widget get buildBody {
    return IndexedStack(
      index: currentIndex,
      children: [
        const HomeScreen(),
        const DhikrScreen(),
        QiblaScreen(isActive: currentIndex == 2),
        const SettingsScreen(),
      ],
    );
  }

  Widget get buildBottomNavigationBar {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inactiveColor =
        Theme.of(context).bottomNavigationBarTheme.unselectedItemColor;
    final activeColor = isDark ? AppColors.accentDark : AppColors.accentLight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PlayBar(),
        Container(
          height: 0.8,
          width: double.infinity,
          color:
              isDark ? AppColors.white.withOpacity(0.08) : AppColors.beigeBorder,
        ),
        ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24.0, sigmaY: 24.0),
            child: Container(
              color: isDark
                  ? AppColors.black4.withOpacity(0.9)
                  : AppColors.beigeBg.withOpacity(0.96),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      _navTab(
                        index: 0,
                        child: SvgPicture.asset(
                          currentIndex == 0
                              ? ImageConstants.homeActiveIcon
                              : ImageConstants.homeInactiveIcon,
                          width: 24,
                          height: 24,
                          color:
                              currentIndex == 0 ? activeColor : inactiveColor,
                        ),
                      ),
                      _navTab(
                        index: 1,
                        child: Icon(
                          currentIndex == 1
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_checked_outlined,
                          size: 24,
                          color:
                              currentIndex == 1 ? activeColor : inactiveColor,
                        ),
                      ),
                      _navTab(
                        index: 2,
                        child: Icon(
                          currentIndex == 2
                              ? Icons.explore_rounded
                              : Icons.explore_outlined,
                          size: 24,
                          color:
                              currentIndex == 2 ? activeColor : inactiveColor,
                        ),
                      ),
                      _navTab(
                        index: 3,
                        child: Builder(
                          builder: (ctx) {
                            final hasUpdate = ctx.select<UpdateProvider, bool>(
                              (u) => u.hasUpdate,
                            );
                            final icon = SvgPicture.asset(
                              currentIndex == 3
                                  ? ImageConstants.moreActiveIcon
                                  : ImageConstants.moreInactiveIcon,
                              width: 24,
                              height: 24,
                              color: currentIndex == 3
                                  ? activeColor
                                  : inactiveColor,
                            );
                            if (!hasUpdate) return icon;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                icon,
                                Positioned(
                                  right: -2,
                                  top: -2,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.accentDark
                                          : AppColors.accentLight,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _navTab({required int index, required Widget child}) {
    return Expanded(
      child: InkWell(
        onTap: () => changeIndex(index),
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Center(child: child),
      ),
    );
  }
}
