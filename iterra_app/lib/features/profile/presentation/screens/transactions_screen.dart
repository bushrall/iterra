import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../handover/presentation/controllers/handover_controller.dart';
import '../controllers/transactions_controller.dart';

/// A ledger: each line is a handover record.
class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final tx = context.watch<TransactionsController>();
    final listings = context.read<ListingRepository>();
    final users = context.read<UserRepository>();
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.transactions),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            for (final r in tx.all)
              Builder(builder: (context) {
                final l = listings.byId(r.listingId);
                final who = users.byId(r.counterpartId);
                final amount = '${r.sold ? '+' : '−'}${Formatters.amount(r.amount)}';
                return Semantics(
                  container: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                    child: Row(children: [
                      SizedBox(width: 44, child: NumText('0${r.recordNo}', style: t.caption.copyWith(color: c.textTertiary))),
                      SizedBox(width: 44, child: ItemPlate.listing(l, aspectRatio: 1, borderRadius: BorderRadius.circular(12), iconScale: .4)),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(context.loc(l.title), style: t.small.copyWith(color: c.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text.rich(TextSpan(style: t.caption, children: [
                            TextSpan(text: '${r.sold ? s.soldTo : s.boughtFrom} ${who.name} · '),
                            TextSpan(text: r.date, style: t.numOf(t.caption)),
                          ])),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        NumText(amount, style: t.price.copyWith(color: r.sold ? c.textPrimary : c.textSecondary)),
                        const SizedBox(height: 4),
                        if (r.rated)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            AppIcon(AppIcons.check, size: 12, color: c.textSecondary),
                            const SizedBox(width: 3),
                            Text(s.rated, style: t.caption),
                          ])
                        else
                          AppLinkButton(
                            label: s.rateAction,
                            showChevron: false,
                            onPressed: () {
                              context.read<HandoverController>().startReview(r);
                              context.push(Routes.review);
                            },
                          ),
                      ]),
                    ]),
                  ),
                );
              }),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: Text(s.olderRecords(TransactionsController.olderRecords), style: t.caption, textAlign: TextAlign.center),
            ),
          ]),
        ),
      ],
    );
  }
}
