/// The page a finished workout's Share button opens: its cards side by
/// side to swipe through, a few choices about the picture, and one button
/// that hands the chosen card to the phone's own share sheet, which
/// reaches every app installed (Instagram's stories and feed, WhatsApp,
/// Messages, TikTok, Strava's own app, Photos) with nothing for any of
/// them built here.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'share_cards.dart';
import 'share_workout.dart';

/// Open the share page for a finished workout, with its records found
/// first (the lifts' histories, from the phone), so it opens whole.
Future<void> openShareWorkout(
  BuildContext context,
  ShareWorkout Function(GetExerciseProgressResponse? progress) build,
) async {
  GetExerciseProgressResponse? progress;
  try {
    progress = await context
        .read<WorkoutServiceWrapper>()
        .getExerciseProgress();
  } catch (e) {
    debugPrint('Share: no lift history, so no records: $e');
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      settings: const RouteSettings(name: '/workout/:id/share'),
      builder: (_) => ShareScreen(workout: build(progress)),
    ),
  );
}

class ShareScreen extends StatefulWidget {
  final ShareWorkout workout;
  const ShareScreen({super.key, required this.workout});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  late final List<ShareTemplate> _templates = templatesFor(widget.workout);
  late final Map<ShareTemplate, GlobalKey> _keys = {
    for (final t in _templates) t: GlobalKey(),
  };
  final _pages = PageController(viewportFraction: 0.78);
  final _shareButton = GlobalKey();
  int _at = 0;
  bool _weights = true;
  File? _photo;
  bool _busy = false;

  ShareTemplate get _current => _templates[_at];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2160,
      );
      if (picked == null || !mounted) return;
      setState(() => _photo = File(picked.path));
    } catch (e) {
      debugPrint('Share: no photo: $e');
    }
  }

  /// The current card at full size (1080 × 1920), as a PNG.
  Future<File> _render() async {
    final boundary =
        _keys[_current]!.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(
      pixelRatio: 1080 / ShareCard.size.width,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/schlift-${widget.workout.id}-${_current.name}.png',
    );
    await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
    return file;
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _render();
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: copy.share.message,
          // Where an iPad's share popover points.
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      debugPrint('Share: $e');
      ErrorModalService.showError(copy.share.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = context.watch<SettingsProvider>();
    final look = ShareLook(
      weights: _weights,
      photo: _photo,
      plateColor: settings.plateColor,
    );
    final sticker = _current == ShareTemplate.sticker;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(AppIcons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: PageTitle(copy.share.title),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _templates.length,
                onPageChanged: (i) => setState(() => _at = i),
                itemBuilder: (context, i) {
                  final template = _templates[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio:
                            ShareCard.size.width / ShareCard.size.height,
                        child: _Preview(
                          clear:
                              template == ShareTemplate.sticker &&
                              _photo == null,
                          child: RepaintBoundary(
                            key: _keys[template],
                            child: ShareCard(
                              template: template,
                              workout: widget.workout,
                              look: look,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (var i = 0; i < _templates.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_templates[i].label),
                        selected: i == _at,
                        onSelected: (_) => _pages.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.share.showWeights,
                      style: TextStyle(
                        fontSize: t.size.bodyLg,
                        fontWeight: t.weight.medium,
                        color: t.text,
                      ),
                    ),
                  ),
                  Switch(
                    value: _weights,
                    onChanged: (v) => setState(() => _weights = v),
                  ),
                ],
              ),
            ),
            if (sticker)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(AppIcons.camera),
                        label: Text(
                          _photo == null
                              ? copy.share.addPhoto
                              : copy.share.changePhoto,
                        ),
                        onPressed: _pickPhoto,
                      ),
                    ),
                    if (_photo != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _photo = null),
                          child: Text(copy.share.clear),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: _shareButton,
                  icon: const Icon(AppIcons.export),
                  label: Text(copy.share.send),
                  onPressed: _busy ? null : _share,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A card shrunk to fit the page, its corners rounded and lifted off it;
/// a see-through one shows the checks a see-through picture is shown on.
class _Preview extends StatelessWidget {
  final Widget child;
  final bool clear;
  const _Preview({required this.child, required this.clear});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: t.brLg,
        boxShadow: [
          BoxShadow(color: t.scrim, blurRadius: 18, spreadRadius: -6),
        ],
      ),
      child: ClipRRect(
        borderRadius: t.brLg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (clear) CustomPaint(painter: _Checks(t.surfaceHigh, t.hint)),
            FittedBox(child: child),
          ],
        ),
      ),
    );
  }
}

class _Checks extends CustomPainter {
  final Color a;
  final Color b;
  _Checks(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final pa = Paint()..color = a;
    final pb = Paint()..color = b;
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = 0; x * cell < size.width; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell, cell),
          (x + y).isEven ? pa : pb,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Checks old) => old.a != a || old.b != b;
}
