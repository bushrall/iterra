import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../data/models/listing.dart';
import 'listing_cards.dart';

/// One row of the two-column feed. Both tiles share the height of the
/// taller one, so long titles or large text never clip.
class ListingGridRow extends StatelessWidget {
  const ListingGridRow({super.key, required this.left, this.right, required this.onOpen});

  final Listing left;
  final Listing? right;
  final ValueChanged<Listing> onOpen;

  /// Number of rows needed for [count] listings.
  static int rowCount(int count) => (count + 1) ~/ 2;

  @override
  Widget build(BuildContext context) {
    final r = right;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: ListingTile(listing: left, onTap: () => onOpen(left))),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: r == null ? const SizedBox.shrink() : ListingTile(listing: r, onTap: () => onOpen(r))),
      ]),
    );
  }
}
