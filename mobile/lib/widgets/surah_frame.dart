import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';

/// Turns a black and white image into a [color] on a transparent background.
ColorFilter inkFilter(Color color) => ColorFilter.matrix([
  0, 0, 0, 0, color.r * 255, //
  0, 0, 0, 0, color.g * 255,
  0, 0, 0, 0, color.b * 255,
  -0.2126, -0.7152, -0.0722, 1, 0,
]);

/// The ornate frame with the name of a surah.
class SurahFrame extends ConsumerWidget {
  const SurahFrame({super.key, required this.surah, required this.color});

  static const _size = Size(1194, 148);

  final int surah;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The first glyphs are the word "surah" and its calligraphic complement.
    final name = 'ﰦﮌ${ref.watch(glyphsProvider).surahName(surah)}';
    return Semantics(
      label: ref.watch(surahNamesProvider)[surah - 1],
      header: true,
      excludeSemantics: true,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: _size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ColorFiltered(
                colorFilter: inkFilter(color),
                child: Image.asset('assets/images/sura_box.png'),
              ),
              Text(
                name,
                textDirection: TextDirection.rtl,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: 'QCF_BSML',
                  fontSize: 92,
                  height: 1,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BasmalahImage extends StatelessWidget {
  const BasmalahImage({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ColorFiltered(
    colorFilter: inkFilter(color),
    child: Image.asset(
      'assets/images/basmalah.png',
      semanticLabel: 'بسم الله الرحمن الرحيم',
    ),
  );
}
