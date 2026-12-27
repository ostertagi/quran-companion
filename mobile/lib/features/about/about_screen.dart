import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';

const _sources = {
  'QPC Developer Portal': 'https://qurancomplex.gov.sa/en/techquran/dev/',
  'fawazahmed0/quran-api': 'https://github.com/fawazahmed0/quran-api',
  'EveryAyah': 'https://everyayah.com/recitations_ayat.html',
  'AlQuran Cloud CDN': 'https://alquran.cloud/cdn',
  'Ayat': 'https://quran.ksu.edu.sa/index.php',
  'Quran.com API': 'https://api-docs.quran.com/',
  'Mosshaf': 'https://mosshaf.com',
  'QUL': 'https://qul.tarteel.ai/',
  'AlBitaqat': 'https://albitaqat.com',
};

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final version = ref.watch(environmentProvider).version;

    Widget link(String title, String url) => ListTile(
      title: Text(title),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    );
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: context.textTheme.titleSmall?.copyWith(
          color: context.colors.primary,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutApp)),
      body: SafeArea(
        child: ListView(
          children: [
            const SizedBox(height: 16),
            Image.asset('assets/images/logo.png', height: 96),
            const SizedBox(height: 12),
            Text(
              l10n.appName,
              textAlign: TextAlign.center,
              style: context.textTheme.headlineSmall,
            ),
            Text(
              '${l10n.version} $version',
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${l10n.aboutText}\n\n${l10n.portNotice}',
                textAlign: TextAlign.center,
              ),
            ),
            title(l10n.usefulLinks),
            link(
              l10n.projectHomepage,
              'https://github.com/ostertagi/quran-companion',
            ),
            link(
              l10n.originalProject,
              'https://github.com/0xzer0x/quran-companion',
            ),
            link(
              '${l10n.licensedUnder} ${l10n.waqfLicense}',
              'https://ojuba.org/waqf-2.0:رخصة_وقف_العامة',
            ),
            ListTile(
              title: Text(
                MaterialLocalizations.of(context).viewLicensesButtonLabel,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: l10n.appName,
                applicationVersion: version,
              ),
            ),
            title(l10n.credits),
            for (final MapEntry(key: name, value: url) in _sources.entries)
              link(name, url),
          ],
        ),
      ),
    );
  }
}
