/// On the summary of a workout whose exercises diverged from its template,
/// or that started empty: fold what you actually did back into a template.
/// A section of the page, not a popup; answered either way, it goes.
/// Templates stay lists of exercises — this saves the movements, never the
/// weights (those are planned per exercise).
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

class TemplateOfferSection extends StatefulWidget {
  final TemplateOffer offer;
  final WorkoutProvider provider;

  /// Saved or declined: the page takes the section away.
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

  bool get _isNew => widget.offer.templateId.isEmpty;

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
    final name = _isNew
        ? _nameController.text.trim()
        : widget.offer.templateName;
    if (name.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      // An existing template keeps everything but its exercises (its
      // place in the rotation, where it came from).
      final existing = _isNew
          ? null
          : widget.provider.templates
                .where((t) => t.id == widget.offer.templateId)
                .firstOrNull;
      final template = existing != null
          ? (existing.deepCopy()
              ..exercises.clear()
              ..exercises.addAll(widget.offer.exercises))
          : (WorkoutTemplate()
              ..id = widget.offer.templateId
              ..name = name
              ..exercises.addAll(widget.offer.exercises));
      await widget.provider.saveTemplate(template);
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy.templateUpdate.saveFailed.replaceAll('{error}', '$e'),
            ),
          ),
        );
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.offer.exercises.map(exerciseName).join(', ');

    final t = context.tokens;
    return FlatSection(
      label: _isNew
          ? copy.templateUpdate.newTitle
          : copy.templateUpdate.updateTitle.replaceAll(
              '{name}',
              widget.offer.templateName,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isNew
                ? copy.templateUpdate.newBody
                : copy.templateUpdate.updateBody,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
          const SizedBox(height: 8),
          Text(
            names,
            style: TextStyle(
              fontSize: t.size.bodyLg,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
          if (_isNew) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: copy.templateUpdate.nameLabel,
                hintText: copy.templateUpdate.nameHint,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _isSaving ? null : widget.onDone,
                child: Text(
                  _isNew
                      ? copy.templateUpdate.newDecline
                      : copy.templateUpdate.updateDecline,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed:
                    _isSaving || (_isNew && _nameController.text.trim().isEmpty)
                    ? null
                    : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _isNew
                            ? copy.templateUpdate.newConfirm
                            : copy.templateUpdate.updateConfirm,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
