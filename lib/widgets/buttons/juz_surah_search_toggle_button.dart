import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../providers/search_provider.dart';
import '../animation/fade_indexed_stack.dart';
import '../bars/custom_search_bar.dart';

class JuzSurahSearchToggleButton extends StatelessWidget {
  final EJuzSurahToggleOptions toggleListType;
  final Function(EJuzSurahToggleOptions)? onChanged;
  final Function(EToggleSearchOptions)? onTapSearchButton;
  final int toggleSearchButtonIndex;

  const JuzSurahSearchToggleButton({
    super.key,
    required this.toggleListType,
    required this.onChanged,
    required this.toggleSearchButtonIndex,
    required this.onTapSearchButton,
  });

  @override
  Widget build(BuildContext context) {
    return FadeIndexedStack(
      index: toggleSearchButtonIndex,
      children: [
        buildJuzSurahSearchToggles(context),
        const CustomSearchBar(),
      ],
    );
  }

  Widget buildJuzSurahSearchToggles(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(kSizeL, 10, kSizeL, 8),
      child: Row(
        children: [
          Expanded(child: buildJuzAndSurahToggles(context)),
          const SizedBox(width: 8),
          buildSearchButton(context),
        ],
      ),
    );
  }

  Widget buildSearchButton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final iconColor = isDark ? AppColors.grey : AppColors.beigeInk;
    return InkWell(
      onTap: () {
        onTapSearchButton!((EToggleSearchOptions.searchField));
        context.read<SearchProvider>().searchBarFocusNode.requestFocus();
      },
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        width: 40,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isDark ? Colors.white10 : AppColors.beigeBorder,
            width: 0.7,
          ),
        ),
        child: SvgPicture.asset(
          ImageConstants.searchIcon,
          color: iconColor,
        ),
      ),
    );
  }

  Widget buildJuzAndSurahToggles(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackBg = isDark ? AppColors.black : AppColors.beigeSurface;
    final thumbBg = isDark ? AppColors.black5 : AppColors.beigeBg;
    final activeText = isDark ? AppColors.white : AppColors.beigeInk;
    final inactiveText = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;

    return Container(
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark ? Colors.white10 : AppColors.beigeBorder,
          width: 0.7,
        ),
      ),
      child: CupertinoSlidingSegmentedControl<int>(
        backgroundColor: trackBg,
        thumbColor: thumbBg,
        groupValue: toggleListType.index,
        children: {
          1: SizedBox(
            height: 34,
            child: Center(
              child: Text(
                context.translate.surah,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: toggleListType.index == 1 ? activeText : inactiveText,
                ),
              ),
            ),
          ),
          0: SizedBox(
            height: 34,
            child: Center(
              child: Text(
                context.translate.juz,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: toggleListType.index == 0 ? activeText : inactiveText,
                ),
              ),
            ),
          ),
        },
        onValueChanged: (value) {
          if (value == null) return;
          onChanged!(EJuzSurahToggleOptions.values[value]);
        },
      ),
    );
  }
}
