import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../features/saved/presentation/controllers/favorites_controller.dart';
import '../feedback/app_toast.dart';
import 'app_icon_button.dart';

/// Heart toggle bound to [FavoritesController]; shows the "Saved" toast.
class FavouriteButton extends StatelessWidget {
  const FavouriteButton({super.key, required this.listingId, this.size = 42, this.style = AppIconButtonStyle.glass});

  final String listingId;
  final double size;
  final AppIconButtonStyle style;

  @override
  Widget build(BuildContext context) {
    final on = context.select<FavoritesController, bool>((f) => f.isFavourite(listingId));
    final s = context.strings;
    return AppIconButton(
      icon: on ? AppIcons.heartFilled : AppIcons.heart,
      size: size,
      style: on ? AppIconButtonStyle.solid : style,
      selected: on,
      semanticLabel: s.favouriteLabel,
      onPressed: () {
        final saved = context.read<FavoritesController>().toggle(listingId);
        if (saved) AppToast.show(context, s.savedToast, icon: AppIcons.heartFilled);
      },
    );
  }
}
