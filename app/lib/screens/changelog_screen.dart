/// Behind the scenes → Changelog, and the version in the menu: every
/// release and what changed in it, newest first. The list is the repo's
/// `changes/<version>.md`, bundled by `scripts/changes.py`.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/utils.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'open_loaded.dart';

/// One release: its version, the day it was cut and its changes.
class Release {
  final String version;
  final DateTime date;
  final List<String> changes;

  const Release(this.version, this.date, this.changes);

  static Future<List<Release>> readAll() async {
    final raw = await rootBundle.loadString(
      'assets/changelog/changelog.json',
      cache: false,
    );
    return [
      for (final r in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
        Release(
          r['version'] as String,
          DateTime.parse(r['date'] as String),
          (r['changes'] as List).cast<String>(),
        ),
    ];
  }
}

/// Open the page with the releases read ([openLoaded]).
Future<void> openChangelog(BuildContext context) =>
    openLoaded(context, '/changelog', Release.readAll);

class ChangelogScreen extends StatefulWidget {
  final List<Release>? loaded;
  const ChangelogScreen({super.key, this.loaded});

  @override
  State<ChangelogScreen> createState() => _ChangelogScreenState();
}

class _ChangelogScreenState extends State<ChangelogScreen> {
  late List<Release> _releases = widget.loaded ?? const [];

  @override
  void initState() {
    super.initState();
    if (widget.loaded != null) return;
    Release.readAll().then((read) {
      if (mounted) setState(() => _releases = read);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: PageTitle(copy.changelog.title)),
    body: ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _releases.length,
      itemBuilder: (_, i) => _ReleaseEntry(_releases[i]),
    ),
  );
}

class _ReleaseEntry extends StatelessWidget {
  final Release release;
  const _ReleaseEntry(this.release);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final date = release.date;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  release.version,
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.title,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
              ),
              Text(
                '${shortDate(date)}, ${date.year}',
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ],
          ),
          for (final change in release.changes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '+',
                    style: t.mono(
                      TextStyle(fontSize: t.size.body, color: t.primary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      change,
                      style: TextStyle(fontSize: t.size.body, color: t.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
