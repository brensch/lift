/// The sheet that picks the food a lifetime's calories are counted in,
/// opened by tapping that total in the menu: every food the core lists,
/// each with its calories and what the total would be in it, the one in use
/// ticked. A tap picks one and closes the sheet.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/foods.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// Opens [FoodSheet] for a total of [kcal]; the food tapped is recorded.
Future<void> showFoodSheet(BuildContext context, {required int kcal}) async {
  final settings = context.read<SettingsProvider>();
  final picked = await showModalBottomSheet<Food>(
    context: context,
    routeSettings: const RouteSettings(name: 'sheet/food'),
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: settings,
      child: FoodSheet(kcal: kcal),
    ),
  );
  if (picked != null) await settings.chooseFood(picked);
}

class FoodSheet extends StatelessWidget {
  /// The lifetime's calories, counted in each food.
  final int kcal;

  const FoodSheet({super.key, required this.kcal});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = context.watch<SettingsProvider>();
    final current = settings.food?.key;
    return SafeArea(
      child: SheetScroll(
        top: SheetTop(title: copy.foods.title),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final food in settings.foods)
              FlatRow(
                key: ValueKey('food-${food.key}'),
                label: foodName(food.key),
                subtitle: copy.foods.each.replaceAll('{kcal}', '${food.kcal}'),
                chevron: false,
                onTap: () => Navigator.pop(context, food),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      countIn(kcal, food),
                      style: t.mono(
                        TextStyle(
                          fontSize: t.size.title,
                          fontWeight: t.weight.medium,
                          color: t.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Held open when not ticked, so the figures line up.
                    SizedBox(
                      width: t.size.title,
                      child: food.key == current
                          ? Icon(
                              AppIcons.check,
                              size: t.size.title,
                              color: t.text,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
