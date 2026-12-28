import 'package:flutter_test/flutter_test.dart';
import 'package:quran_companion/data/user_data_repository.dart';
import 'package:quran_companion/data/user_data_transfer.dart';
import 'package:quran_companion/data/verse.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  UserDataRepository createRepository() {
    final database = sqlite3.openInMemory();
    addTearDown(database.close);
    return UserDataRepository(database, pageOf: (verse) => verse.surah);
  }

  test('a verse is bookmarked only once', () {
    final repository = createRepository()
      ..addBookmark(const Verse(3, 1))
      ..addBookmark(const Verse(2, 255))
      ..addBookmark(const Verse(3, 1));
    expect(repository.bookmarks(), const [Verse(2, 255), Verse(3, 1)]);
    repository.removeBookmark(const Verse(3, 1));
    expect(repository.bookmarks(), const [Verse(2, 255)]);
  });

  test('two khatmahs cannot have the same name', () {
    final repository = createRepository();
    final first = repository.addKhatmah('a', Verse.first);
    final second = repository.addKhatmah('b', Verse.first);
    expect(repository.renameKhatmah(second, 'a'), isFalse);
    expect(repository.renameKhatmah(first, 'a'), isTrue);
    expect(repository.renameKhatmah(second, 'c'), isTrue);
    expect(repository.khatmahs().map((k) => k.name), ['a', 'c']);
  });

  test('empty thoughts are deleted', () {
    final repository = createRepository()
      ..saveThoughts(Verse.first, 'text')
      ..saveThoughts(Verse.last, 'other');
    expect(repository.thoughts(Verse.first), 'text');
    repository.saveThoughts(Verse.first, '  ');
    expect(repository.allThoughts(), {Verse.last: 'other'});
  });

  group('transfer', () {
    const all = {...UserDataSection.values};

    void import(UserDataRepository target, String json) {
      final file = UserDataTransfer.parse(json);
      UserDataTransfer(target).import(file.data, file.sections);
    }

    test('an export can be imported, even twice', () {
      final source = createRepository()
        ..addBookmark(const Verse(2, 255))
        ..addKhatmah('Ramadan', const Verse(18, 10))
        ..saveThoughts(const Verse(1, 5), 'text');
      final json = UserDataTransfer(source).export(all);

      final target = createRepository()..addBookmark(Verse.first);
      import(target, json);
      import(target, json);
      expect(target.bookmarks(), const [Verse(1, 1), Verse(2, 255)]);
      expect(target.khatmahs().single.name, 'Ramadan');
      expect(target.khatmahs().single.verse, const Verse(18, 10));
      expect(target.allThoughts(), {const Verse(1, 5): 'text'});
    });

    test('a khatmah with a used name gets another one', () {
      final target = createRepository()..addKhatmah('a', Verse.first);
      import(
        target,
        '{"khatmah": [{"name": "a", '
        '"verse": {"page": 50, "surah": 3, "number": 0}}]}',
      );
      expect(target.khatmahs().map((k) => k.name), ['a', 'a (2)']);
      expect(target.khatmahs().last.verse, const Verse(3, 1));
    });

    test('nothing is imported from an invalid file', () {
      final target = createRepository();
      expect(
        () => import(
          target,
          '{"bookmarks": [{"page": 1, "surah": 1, "number": 1}, '
          '{"page": 1, "surah": 1, "number": 8}]}',
        ),
        throwsFormatException,
      );
      expect(target.bookmarks(), isEmpty);
      for (final json in ['', '[]', '{}', '{"bookmarks": 1}']) {
        expect(() => UserDataTransfer.parse(json), throwsFormatException);
      }
    });
  });
}
