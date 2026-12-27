import 'dart:convert';

import 'user_data_repository.dart';
import 'verse.dart';

enum UserDataSection { bookmarks, khatmah, thoughts }

/// Imports and exports user data as JSON, in the format of the desktop
/// application.
class UserDataTransfer {
  const UserDataTransfer(this._repository);

  final UserDataRepository _repository;

  String export(Set<UserDataSection> sections) =>
      const JsonEncoder.withIndent('    ').convert({
        if (sections.contains(UserDataSection.bookmarks))
          'bookmarks': [
            for (final verse in _repository.bookmarks()) _verseToJson(verse),
          ],
        if (sections.contains(UserDataSection.khatmah))
          'khatmah': [
            for (final khatmah in _repository.khatmahs())
              {
                // The name of the initial khatmah depends on the language.
                'name': khatmah.name.isEmpty ? 'Default' : khatmah.name,
                'verse': _verseToJson(khatmah.verse.orFirst),
              },
          ],
        if (sections.contains(UserDataSection.thoughts))
          'thoughts': [
            for (final MapEntry(key: verse, value: text)
                in _repository.allThoughts().entries)
              {'verse': _verseToJson(verse), 'text': text},
          ],
      });

  /// Parses [json] and returns the sections that it contains.
  ///
  /// Throws a [FormatException] when it is not a valid export.
  static ({Map<String, dynamic> data, Set<UserDataSection> sections}) parse(
    String json,
  ) {
    final data = jsonDecode(json);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Not a JSON object');
    }
    final sections = {
      for (final section in UserDataSection.values)
        if (data[section.name] is List) section,
    };
    if (sections.isEmpty) {
      throw const FormatException('Missing bookmarks, khatmah and thoughts');
    }
    return (data: data, sections: sections);
  }

  /// Imports [sections] of [data]. Existing bookmarks and khatmahs are kept,
  /// while thoughts replace those of the same verse.
  ///
  /// Throws a [FormatException], and imports nothing, if an entry is invalid.
  void import(Map<String, dynamic> data, Set<UserDataSection> sections) =>
      _repository.transaction(() {
        if (sections.contains(UserDataSection.bookmarks)) {
          for (final item in data['bookmarks'] as List) {
            _repository.addBookmark(_verseFromJson(item));
          }
        }
        if (sections.contains(UserDataSection.khatmah)) {
          for (final item in data['khatmah'] as List) {
            if (item case {'name': final String name, 'verse': final verse}
                when name.isNotEmpty) {
              _addKhatmah(name, _verseFromJson(verse));
            } else {
              throw FormatException('Invalid khatmah', item);
            }
          }
        }
        if (sections.contains(UserDataSection.thoughts)) {
          for (final item in data['thoughts'] as List) {
            if (item case {'text': final String text, 'verse': final verse}) {
              _repository.saveThoughts(_verseFromJson(verse), text);
            } else {
              throw FormatException('Invalid thoughts', item);
            }
          }
        }
      });

  void _addKhatmah(String name, Verse verse) {
    final existing = _repository.khatmahs();
    // Importing the same file twice must not duplicate its khatmahs.
    if (existing.any((k) => k.name == name && k.verse.orFirst == verse)) return;
    final names = {for (final khatmah in existing) khatmah.name};
    var unique = name;
    for (var i = 2; names.contains(unique); i++) {
      unique = '$name ($i)';
    }
    _repository.addKhatmah(unique, verse);
  }

  Map<String, int> _verseToJson(Verse verse) => {
    'page': _repository.pageOf(verse),
    'surah': verse.surah,
    'number': verse.number,
  };

  static Verse _verseFromJson(Object? json) {
    if (json case {'surah': final int surah, 'number': final int number}) {
      final verse = Verse(surah, number);
      if (verse.isValid) return verse;
      // The desktop application saves the position of a khatmah as verse 0
      // when it is stopped on a basmalah.
      if (number == 0 && Verse(surah, 1).isValid) return Verse(surah, 1);
    }
    throw FormatException('Invalid verse', json);
  }
}
