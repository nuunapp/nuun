import 'package:flutter/material.dart';
import 'package:the_open_quran/constants/constants.dart';

import '../models/surah_model.dart';
import 'cards/surah_card.dart';

class JuzCategoryListWidget extends StatelessWidget {
  final List<List<SurahModel>> juzList;
  final EJuzListType listType;
  final Function(EJuzListType newListType) onChangedListType;
  final Function(int juzId) onTapGridCard;
  final Function(int surahId) onTapSurahCard;

  const JuzCategoryListWidget({
    Key? key,
    required this.juzList,
    this.listType = EJuzListType.list,
    required this.onChangedListType,
    required this.onTapGridCard,
    required this.onTapSurahCard,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: juzList.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: kSizeXL),
      itemBuilder: (context, juzIndex) {
        int juzId = juzIndex + 1;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6, bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "${context.translate.juz} $juzId",
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.grey3
                        : AppColors.beigeInkMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
            ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, surahIndex) {
                final surah = juzList[juzIndex][surahIndex];
                return SurahCard(
                  surahModel: surah,
                  onTap: () => onTapSurahCard(surah.id ?? 1),
                );
              },
              separatorBuilder: (context, surahIndex) =>
                  const SizedBox(height: 8),
              itemCount: juzList[juzIndex].length,
            ),
            const SizedBox(height: kSizeL),
          ],
        );
      },
    );
  }
}
