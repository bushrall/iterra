import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';

/// Blocked people: clear consequences, easy unblock.
class BlockedPeopleScreen extends StatelessWidget {
  const BlockedPeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final deals = context.watch<ConversationsController>();
    final users = context.read<UserRepository>();
    final ids = deals.blockedUserIds;
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.blockedTitle),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            Text(s.blockedIntro, style: t.body),
            const SizedBox(height: AppSpacing.md),
            if (ids.isEmpty)
              StateView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                icon: AppIcons.block,
                meta: s.blockedCount(0),
                title: s.noOneBlocked,
                body: s.noOneBlockedBody,
              )
            else
              for (final id in ids)
                Builder(builder: (context) {
                  final u = users.byId(id);
                  return ListRow(
                    leading: Avatar(asset: u.avatar, name: u.name, size: 44, grayscale: true),
                    title: u.name,
                    subtitle: '${s.statusBlocked} · 28.11.26',
                    trailing: AppButton.secondary(
                      label: s.unblock,
                      size: AppButtonSize.small,
                      onPressed: () {
                        deals.unblock(id);
                        AppToast.show(context, s.unblocked(u.name), icon: AppIcons.check);
                      },
                    ),
                  );
                }),
          ]),
        ),
      ],
    );
  }
}
