import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../../providers/quran_provider.dart';

class TranslationReadingSegmentedButton extends StatelessWidget {
  const TranslationReadingSegmentedButton({
    Key? key,
    required this.initialIndex,
    required this.onValueChanged,
  }) : super(key: key);

  final int initialIndex;
  final Function(int index) onValueChanged;

  @override
  Widget build(BuildContext context) {
    final pageTheme = context.watch<QuranProvider>().surahDetailsPageThemeColor;
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<int>(
        backgroundColor: pageTheme.switchBackgroundColor,
        thumbColor: pageTheme.switchSelectColor,
        padding: const EdgeInsets.all(3),
        groupValue: initialIndex,
        children: {
          0: SizedBox(
            height: 38,
            child: Center(
              child: Text(
                context.translate.translation,
                style: context.theme.textTheme.headlineSmall?.copyWith(
                  color: initialIndex == 0
                      ? pageTheme.textColor
                      : pageTheme.switchUnselectTextColor,
                ),
              ),
            ),
          ),
          1: SizedBox(
            height: 38,
            child: Center(
              child: Text(
                context.translate.reading,
                style: context.theme.textTheme.headlineSmall?.copyWith(
                  color: initialIndex == 1
                      ? pageTheme.textColor
                      : pageTheme.switchUnselectTextColor,
                ),
              ),
            ),
          ),
        },
        onValueChanged: (value) {
          if (value == null) return;
          onValueChanged(value);
        },
      ),
    );
  }
}
