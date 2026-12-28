import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../about/about_screen.dart';
import '../bookmarks/bookmarks_screen.dart';
import '../content/content_screen.dart';
import '../copy/copy_dialog.dart';
import '../data_transfer/data_transfer.dart';
import '../downloads/downloads_screen.dart';
import '../khatmah/khatmah_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../share/share_image_screen.dart';
import '../votd/verse_of_the_day.dart';

/// The menu of the app.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final verse = ref.watch(currentVerseProvider).orFirst;
    // Actions outlive the drawer, so they use the context of the reader.
    final reader = Scaffold.of(context).context;

    Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
    Widget screen(IconData icon, String label, Widget screen) =>
        item(icon, label, () => reader.push(screen));

    return Drawer(
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 12,
              children: [
                Image.asset('assets/images/logo.png', width: 48),
                Expanded(
                  child: Text(
                    l10n.appName,
                    style: context.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          screen(Icons.search, l10n.verseSearch, const SearchScreen()),
          screen(
            Icons.bookmark_outline,
            l10n.bookmarks,
            const BookmarksScreen(),
          ),
          screen(Icons.checklist, l10n.khatmah, const KhatmahScreen()),
          screen(
            Icons.menu_book_outlined,
            l10n.tafsir,
            ContentScreen(verse: verse, tab: ContentTab.tafsir),
          ),
          item(
            Icons.today_outlined,
            l10n.verseOfTheDay,
            () => showVerseOfTheDay(reader),
          ),
          const Divider(),
          item(
            Icons.copy_all_outlined,
            l10n.advancedCopy,
            () => showCopyDialog(reader),
          ),
          screen(
            Icons.image_outlined,
            l10n.shareAsImage,
            ShareImageScreen(verse: verse),
          ),
          const Divider(),
          screen(
            Icons.download_outlined,
            l10n.downloadManager,
            const DownloadsScreen(),
          ),
          item(
            Icons.file_download_outlined,
            l10n.importData,
            () => importUserData(reader),
          ),
          item(
            Icons.file_upload_outlined,
            l10n.exportData,
            () => exportUserData(reader),
          ),
          const Divider(),
          screen(
            Icons.settings_outlined,
            l10n.preferences,
            const SettingsScreen(),
          ),
          screen(Icons.info_outline, l10n.aboutApp, const AboutScreen()),
        ],
      ),
    );
  }
}
