/// Behind the scenes → Changelog, and the version in the menu: every
/// release and what changed in it, newest first. The list is the repo's
/// `changes/<version>.md`, bundled by `scripts/changes.py`.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pbenum.dart' show AppMoment;
import '../logic/utils.dart';
import '../services/achievements_won.dart';
import '../theme/app_icons.dart';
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

/// A line of the list: a release's heading, or one of its changes. Each is
/// a row of its own, so the list only builds those on screen: a release can
/// have over a hundred changes.
class _Line {
  final Release release;

  /// Null for the heading.
  final String? change;

  /// What the search looks in.
  final String lower;

  _Line(this.release, [this.change])
    : lower = (change ?? release.version).toLowerCase();
}

class _ChangelogScreenState extends State<ChangelogScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// Every line, and those the search leaves: worked out when either
  /// changes, never while scrolling.
  List<_Line> _all = const [];
  List<_Line> _shown = const [];

  @override
  void initState() {
    super.initState();
    context.read<AchievementsWon?>()?.did(
      AppMoment.APP_MOMENT_READ_RELEASE_NOTES,
    );
    final loaded = widget.loaded;
    if (loaded != null) {
      _take(loaded);
      return;
    }
    Release.readAll().then((read) {
      if (mounted) setState(() => _take(read));
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _take(List<Release> releases) {
    _all = [
      for (final r in releases) ...[
        _Line(r),
        for (final change in r.changes) _Line(r, change),
      ],
    ];
    _shown = _matching(_search.text);
  }

  /// The changes with every word of [query] in them, under their releases'
  /// headings; a release whose version has it is shown whole.
  List<_Line> _matching(String query) {
    final words = query.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return _all;
    bool has(_Line line) => words.every(line.lower.contains);
    final found = <_Line>[];
    late _Line heading;
    var whole = false;
    for (final line in _all) {
      if (line.change == null) {
        heading = line;
        whole = has(line);
        if (whole) found.add(line);
      } else if (whole) {
        found.add(line);
      } else if (has(line)) {
        if (found.isEmpty || found.last.release != line.release) {
          found.add(heading);
        }
        found.add(line);
      }
    }
    return found;
  }

  void _find(String query) {
    setState(() => _shown = _matching(query));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.changelog.title)),
      body: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: TextField(
              key: const ValueKey('changelog-search'),
              controller: _search,
              onChanged: _find,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: copy.changelog.searchHint,
                prefixIcon: const Icon(AppIcons.search, size: 20),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(AppIcons.close, size: 18),
                        onPressed: () {
                          _search.clear();
                          _find('');
                        },
                      ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: _shown.isEmpty && _all.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      copy.changelog.noneFound,
                      style: TextStyle(fontSize: t.size.body, color: t.muted),
                    ),
                  )
                // Always there and draggable: it's a long way down.
                : Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    interactive: true,
                    thickness: 6,
                    radius: Radius.circular(t.radiusXs),
                    child: ListView.builder(
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: _shown.length,
                      itemBuilder: (_, i) {
                        final line = _shown[i];
                        final change = line.change;
                        return change == null
                            ? _ReleaseHeading(line.release, first: i == 0)
                            : _ChangeRow(change);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseHeading extends StatelessWidget {
  final Release release;

  /// The search's line is over it already.
  final bool first;

  const _ReleaseHeading(this.release, {required this.first});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final date = release.date;
    return Container(
      margin: EdgeInsets.only(top: first ? 0 : 18),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: t.hairline)),
            ),
      child: Row(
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
    );
  }
}

class _ChangeRow extends StatelessWidget {
  final String change;
  const _ChangeRow(this.change);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '+',
            style: t.mono(TextStyle(fontSize: t.size.body, color: t.primary)),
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
    );
  }
}
