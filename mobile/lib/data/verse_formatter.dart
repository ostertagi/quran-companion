import 'package:intl/intl.dart';

final _verseNumber = RegExp('[\\s\u00A0]*(﴿.*﴾|[\uFB50-\uFDFF]+)\\s*\$');
final _markup = RegExp(r'<[a-zA-Z/][^>]*>');

/// Removes the number at the end of the text of a verse.
String withoutVerseNumber(String text) =>
    text.replaceFirst(_verseNumber, '').trim();

/// Converts the content of a tafsir or translation to HTML.
///
/// Content that is supposed to be plain text sometimes has markup.
String contentToHtml(String text, {required bool isPlainText}) {
  if (!isPlainText || _markup.hasMatch(text)) return text;
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('\n', '<br>');
}

/// Removes the markup from the content of a tafsir or translation.
String contentToPlainText(String text) =>
    text.replaceAll('<br>', '\n').replaceAll(_markup, '');

bool isRtl(String text) =>
    Bidi.detectRtlDirectionality(text.replaceAll(_markup, ''));
