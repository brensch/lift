/// The food a lifetime's calories are counted in, from the menu's total:
/// every food the core lists, one compact row each (its emoji, its name,
/// the calories in one, and what the total would be in it), the one in use
/// marked. A tap picks a row on the page; Save records it and closes the
/// page. Back without saving changes nothing.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/foods.dart';
import '../providers/settings_provider.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'open_loaded.dart';

/// What the page opens with: the foods and the one in use, as the core
/// says, and the lifetime's calories.
class FoodsLoaded {
  final ListFoodsResponse listed;
  final int kcal;

  const FoodsLoaded(this.listed, this.kcal);
}

/// Open the foods page loaded ([openLoaded]) for a lifetime of [kcal].
Future<void> openFoods(BuildContext context, {required int kcal}) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded(
    context,
    '/foods',
    () async => FoodsLoaded(await service.listFoods(), kcal),
  );
}

class FoodScreen extends StatefulWidget {
  /// Read before the page opened ([openFoods]).
  final FoodsLoaded? loaded;

  const FoodScreen({super.key, this.loaded});

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  late List<Food> _foods;
  Food? _current;

  /// The food picked on this page, not yet saved.
  Food? _picked;

  /// The lifetime's calories: null until read, when opened without them.
  int? _kcal;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded != null) {
      _foods = loaded.listed.foods;
      _current = loaded.listed.hasCurrent() ? loaded.listed.current : null;
      _kcal = loaded.kcal;
    } else {
      // Opened without them: the foods the phone already holds, and the
      // calories read.
      final settings = context.read<SettingsProvider>();
      _foods = settings.foods;
      _current = settings.food;
      _readKcal();
    }
    _picked = _current;
  }

  Future<void> _readKcal() async {
    try {
      final all = await context
          .read<WorkoutServiceWrapper>()
          .listWorkoutSummaries();
      final kcal = all.fold(0.0, (sum, w) => sum + w.summary.kcal).round();
      if (mounted) setState(() => _kcal = kcal);
    } catch (e) {
      AppLogger.instance.warn('Food', 'calories not read', error: e);
    }
  }

  Future<void> _save() async {
    final picked = _picked;
    if (picked == null) return;
    setState(() => _saving = true);
    await context.read<SettingsProvider>().chooseFood(picked);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.foods;
    final kcal = _kcal;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  for (final food in _foods)
                    _FoodRow(
                      key: ValueKey('food-${food.key}'),
                      food: food,
                      figure: kcal == null ? '–' : countIn(kcal, food),
                      picked: food.key == _picked?.key,
                      onTap: () => setState(() => _picked = food),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed:
                      _saving ||
                          _picked == null ||
                          _picked?.key == _current?.key
                      ? null
                      : _save,
                  child: Text(c.save),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One food, compact: its emoji, its name over the calories in one, and the
/// total in it; ticked, on the panel colour, when picked.
class _FoodRow extends StatelessWidget {
  final Food food;
  final String figure;
  final bool picked;
  final VoidCallback onTap;

  const _FoodRow({
    super.key,
    required this.food,
    required this.figure,
    required this.picked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: picked ? t.panel : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          child: Row(
            children: [
              Text(
                foodEmoji(food.key),
                style: TextStyle(fontSize: t.size.title, height: 1),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      foodName(food.key),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    Text(
                      copy.foods.each.replaceAll('{kcal}', '${food.kcal}'),
                      style: TextStyle(
                        fontSize: t.size.caption,
                        color: t.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                figure,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.medium,
                    color: t.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Held open when not ticked, so the figures line up.
              SizedBox(
                width: t.size.bodyLg,
                child: picked
                    ? Icon(AppIcons.check, size: t.size.bodyLg, color: t.text)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
