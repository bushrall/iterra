import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/routes/route_names.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/models/listing.dart';
import '../../data/models/recommendation.dart';
import '../../data/remote/api_exception.dart';
import '../../data/repositories/listing_repository.dart';
import 'ed_products.dart';
import 'ed_text.dart';

/// "Similar items" of a product page: the closest ones, and an arrow to all
/// of them. Nothing shows while there is nothing to compare with.
class EdSimilarSection extends StatefulWidget {
  const EdSimilarSection({super.key, required this.listing, required this.index});
  final Listing listing;
  final String index;

  @override
  State<EdSimilarSection> createState() => _EdSimilarSectionState();
}

class _EdSimilarSectionState extends State<EdSimilarSection> {
  static const _shown = 10;
  SimilarItems? _found;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final found = await context.read<ListingRepository>().loadSimilar(widget.listing.id, limit: _shown);
      if (mounted) setState(() => _found = found);
    } on ApiException catch (e) {
      debugPrint('Iterra: similar items not loaded ($e)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<ListingRepository>();
    final items = repo.byIds((_found?.items ?? const []).map((i) => i.listingId)).where((l) => !l.isSold).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EdIndexHeader(index: widget.index, title: context.strings.similarItems, onTap: () => context.push(Routes.similar(widget.listing.id))),
      EdProductRail(listings: items, tileWidth: 140, onOpen: (x) => context.push(Routes.product(x.id))),
    ]);
  }
}
