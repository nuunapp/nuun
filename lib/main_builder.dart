import 'package:flutter/material.dart';

class MainBuilder {
  static Widget builder(BuildContext context, Widget? child) {
    if (child == null) return const SizedBox();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 540) {
          return child;
        }
        return Container(
          color: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFEFEFEC),
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ClipRect(child: child),
          ),
        );
      },
    );
  }
}
