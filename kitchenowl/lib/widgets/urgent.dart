import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/household_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/services/urgent_service.dart';
import 'package:material_ui/material_ui.dart';

/// Red that stays readable as text and icons on the current background.
Color urgentColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.red.shade300
        : Colors.red.shade700;

/// Draws an item card or tile in red while the item is urgent.
class UrgentItemTheme extends StatelessWidget {
  final Item item;
  final Widget child;

  const UrgentItemTheme({super.key, required this.item, required this.child});

  @override
  Widget build(BuildContext context) {
    // Keeps the widget tree the same for items that can't be urgent
    if (item is! ShoppinglistItem) return child;

    return ListenableBuilder(
      listenable: UrgentService.getInstance(),
      child: child,
      builder: (context, child) {
        final theme = Theme.of(context);
        if (!UrgentService.getInstance().isUrgent(item)) {
          return Theme(data: theme, child: child!);
        }
        final color = urgentColor(context);

        return Theme(
          data: theme.copyWith(
            // Background and foreground of selected cards
            colorScheme: theme.colorScheme.copyWith(
              primary: Colors.red.shade700,
              onPrimary: Colors.white,
            ),
            // Everything else
            iconTheme: theme.iconTheme.copyWith(color: color),
            textTheme: theme.textTheme.copyWith(
              bodyMedium: theme.textTheme.bodyMedium?.copyWith(color: color),
              bodySmall: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
          child: child!,
        );
      },
    );
  }
}

/// A category title that is red while one of the category's items is urgent.
class UrgentCategoryTitle extends StatelessWidget {
  final String name;
  final List<Item> items;
  final TextStyle? style;

  const UrgentCategoryTitle({
    super.key,
    required this.name,
    required this.items,
    this.style,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: UrgentService.getInstance(),
        builder: (context, _) => Text(
          name,
          style: items.any(UrgentService.getInstance().isUrgent)
              ? (style ?? const TextStyle())
                  .copyWith(color: urgentColor(context))
              : style,
        ),
      );
}

/// The red exclamation mark that marks or unmarks an item.
class UrgentButton extends StatelessWidget {
  final Item item;

  const UrgentButton({super.key, required this.item});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: UrgentService.getInstance(),
        builder: (context, _) {
          final urgent = UrgentService.getInstance().isUrgent(item);

          return IconButton(
            tooltip: urgent ? 'Not urgent anymore' : 'Mark as urgent',
            isSelected: urgent,
            style: urgent
                ? IconButton.styleFrom(backgroundColor: Colors.red.shade700)
                : null,
            icon: Icon(
              Icons.priority_high_rounded,
              color: urgent ? Colors.white : urgentColor(context),
            ),
            onPressed: () => toggleUrgent(
              context,
              context.read<HouseholdCubit>().state.household,
              item,
            ),
          );
        },
      );
}

Future<void> toggleUrgent(
  BuildContext context,
  Household household,
  Item item,
) async {
  final service = UrgentService.getInstance();
  if (await service.readToken() == null) {
    if (!context.mounted || !await askForUrgentToken(context)) return;
  }
  final ok =
      await service.setUrgent(household, item, !service.isUrgent(item));
  if (!ok && context.mounted) {
    showSnackbar(
      context: context,
      content: const Text(
        "Couldn't reach the notification server, or it rejected the token",
      ),
    );
  }
}

/// Returns whether a token is set afterwards.
Future<bool> askForUrgentToken(BuildContext context) async {
  final token = await showDialog<String>(
    context: context,
    builder: (context) => TextDialog(
      title: 'Notification server token',
      hintText: 'Token with the RW produce permission',
      doneText: AppLocalizations.of(context)!.save,
      // Keeps the keyboard from capitalizing or correcting the token
      textInputType: TextInputType.visiblePassword,
    ),
  );
  if (token != null) await UrgentService.getInstance().writeToken(token);

  return await UrgentService.getInstance().readToken() != null;
}
