import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../providers/app_settings_provider.dart';
import '../../providers/quran_provider.dart';

class PrimaryAppBar extends StatelessWidget implements PreferredSizeWidget {
  @override
  final Size preferredSize;
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final Function()? onPressed;
  final double? bottomHeight;
  final double? elevation;

  const PrimaryAppBar({
    Key? key,
    required this.title,
    this.actions,
    this.leading,
    this.onPressed,
    this.bottomHeight,
    this.elevation,
  })  : preferredSize = const Size.fromHeight(56.0),
        super(key: key);

  @override
  Widget build(BuildContext context) {
    final appSettings = context.watch<AppSettingsProvider>();
    final isDark = appSettings.appThemeMode == EThemeModes.dark;
    final themeToggle = IconButton(
      tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        size: 19,
        color: isDark ? AppColors.grey2 : AppColors.beigeInkMuted,
      ),
      onPressed: () {
        final next = isDark ? EThemeModes.light : EThemeModes.dark;
        appSettings.changeAppTheme(next);
        context.read<QuranProvider>().changeSurahDetailsPageTheme(isDark ? 0 : 3);
      },
    );

    return AppBar(
      toolbarHeight: 56,
      centerTitle: true,
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      title: SvgPicture.asset(
        'assets/icons/nuun_logo.svg',
        width: 26,
        height: 26,
        colorFilter: ColorFilter.mode(
          isDark ? const Color(0xFFF5F5F0) : AppColors.beigeInk,
          BlendMode.srcIn,
        ),
      ),
      leading: leading,
      actions: [
        ...(actions ?? []),
        themeToggle,
        const SizedBox(width: 4),
      ],
      automaticallyImplyLeading: false,
    );
  }
}
