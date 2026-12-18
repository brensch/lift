/// Last on the summary of a workout that started from no template: name it
/// and keep what you did as a new one. Saved, it goes; left alone, it does
/// nothing.
/// Templates stay lists of exercises — this saves the movements, never the
/// weights (those are planned per exercise).
library;

import 'package:material_ui/material_ui.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

class TemplateOfferSection extends StatefulWidget {
  final TemplateOffer offer;
  final WorkoutProvider provider;

  /// Saved: the page takes the section away.
  final VoidCallback onDone;

  const TemplateOfferSection({
    super.key,
    required this.offer,
    required this.provider,
    required this.onDone,
  });

  @override
  State<TemplateOfferSection> createState() => _TemplateOfferSectionState();
}

class _TemplateOfferSectionState extends State<TemplateOfferSection> {
  late final TextEditingController _nameController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final template = WorkoutTemplate()
        ..name = name
        ..exercises.addAll(widget.offer.exercises);
      await widget.provider.saveTemplate(template);
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy.templateUpdate.saveFailed.replaceAll('{error}', sayError(e)),
            ),
          ),
        );
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        20,
        FlatSection.margin,
        4,
      ),
      // One control: the button as tall as the box.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
                decoration: InputDecoration(
                  hintText: copy.templateUpdate.nameLabel,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _isSaving || _nameController.text.trim().isEmpty
                  ? null
                  : _save,
              child: Text(copy.templateUpdate.newConfirm),
            ),
          ],
        ),
      ),
    );
  }
}
