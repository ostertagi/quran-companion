import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';

/// Shows the presentation of [surah]: its names, topics, virtues...
Future<void> showSurahCard(BuildContext context, int surah) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, controller) => Consumer(
          builder: (context, ref, _) {
            final arabic = ref.watch(settingsProvider).isArabic;
            return SingleChildScrollView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Directionality(
                textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
                child: HtmlWidget(
                  ref.watch(contentProvider).surahCard(surah, arabic: arabic),
                  textStyle: TextStyle(
                    fontSize: ref.watch(settingsProvider).contentFontSize,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
