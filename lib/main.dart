import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:the_open_quran/constants/enums.dart';
import 'package:the_open_quran/l10n/app_localizations.dart';
import 'package:the_open_quran/providers/app_settings_provider.dart';
import 'package:the_open_quran/providers/bookmark_provider.dart';
import 'package:the_open_quran/providers/dhikr_provider.dart';
import 'package:the_open_quran/providers/favorites_provider.dart';
import 'package:the_open_quran/providers/player_provider.dart';
import 'package:the_open_quran/providers/quran_provider.dart';
import 'package:the_open_quran/providers/search_provider.dart';
import 'package:the_open_quran/providers/update_provider.dart';
import 'package:the_open_quran/providers/voice_provider.dart';
import 'package:the_open_quran/screens/bottom_nav_bar_screen.dart';
import 'package:the_open_quran/themes/theme.dart';

import 'main_builder.dart';

Future<void> main() async {
  await GetStorage.init('FabrikodQuran');
  WidgetsFlutterBinding.ensureInitialized();
  //debugRepaintRainbowEnabled = false;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: providers,
      child: Consumer<AppSettingsProvider>(
        builder: (context, appSettingProvider, child) {
          return MaterialApp(
            title: "Nūn",
            debugShowCheckedModeBanner: false,
            scrollBehavior: const _AppScrollBehavior(),
            locale: appSettingProvider.appLocale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: MainBuilder.builder,
            localeResolutionCallback:
                appSettingProvider.localeResolutionCallback,
            theme: appSettingProvider.appThemeMode == EThemeModes.dark
                ? darkTheme
                : lightTheme,
            themeAnimationDuration: Duration.zero,
            home: const BottomNavBarScreen(),
          );
        },
      ),
    );
  }

  /// Create App Global Providers
  List<SingleChildWidget> get providers {
    return [
      ChangeNotifierProvider(create: (_) => AppSettingsProvider()),
      ChangeNotifierProvider(create: (_) => QuranProvider(), lazy: false),
      ChangeNotifierProvider(create: (_) => PlayerProvider()),
      ChangeNotifierProvider(create: (_) => FavoritesProvider()),
      ChangeNotifierProvider(create: (_) => BookmarkProvider()),
      ChangeNotifierProvider(create: (_) => DhikrProvider()),
      ChangeNotifierProvider(create: (_) => VoiceProvider()),
      ChangeNotifierProvider(create: (_) => UpdateProvider(), lazy: false),
      ChangeNotifierProvider(create: (_) => SearchProvider(_)),
    ];
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}
