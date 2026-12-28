import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../onboarding/presentation/controllers/session_controller.dart';
import '../../../discovery/picks_controller.dart';
import '../../../saved/presentation/controllers/favorites_controller.dart';
import '../../../../app/app_mode.dart';

/// "Why these?" — explains For You from the preferences the person gave.
Future<void> showWhySheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _WhySheet());

class _WhySheet extends StatelessWidget {
  const _WhySheet();

  Future<void> _forget(BuildContext context) async {
    final s = context.stringsNow;
    final picks = context.read<PicksController>();
    if (!await showConfirmSheet(context, title: s.forgetHistoryTitle, message: s.forgetHistoryBody, confirmLabel: s.forgetHistory, cancelLabel: s.cancel)) return;
    final failure = await picks.forgetHistory();
    if (!context.mounted) return;
    AppToast.show(context, failure == null ? s.historyForgotten : s.apiError(failure));
    if (failure == null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final live = context.isLive;
    final learns = live && context.watch<PicksController>().supported;
    final session = context.watch<SessionController>();
    final chosen = session.interestsChosen;
    final ref = context.read<ReferenceRepository>();
    final saved = context.select<FavoritesController, int>((f) => f.ids.length);
    final interests = session.categories.map((id) => context.loc(ref.category(id).label)).join(', ');
    return AppSheetFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(s.howForYouWorks, style: t.meta),
        const SizedBox(height: AppSpacing.sm),
        AccentText(s.pickedFrom, style: t.display2),
        const SizedBox(height: AppSpacing.lg),
        SpecList.text(context, [
          if (!live) (s.sizes, '${session.size} · 42'),
          (s.budget, chosen ? '${Formatters.amount(session.budget.start)} – ${Formatters.amount(session.budget.end)}' : '—'),
          if (!live) (s.area, '${context.loc(ref.wilaya(session.wilayaId).name)}, 25 km'),
          (s.interests, !chosen || interests.isEmpty ? '—' : interests),
          if (!live) (s.savedItems, '$saved'),
        ]),
        const SizedBox(height: AppSpacing.md),
        Text(!live ? s.whyNote : learns ? s.whyNotePicks : s.whyNoteLive, style: t.small),
        const SizedBox(height: AppSpacing.lg),
        Row(children: [
          Expanded(
            child: AppButton.primary(
              label: s.editPreferences,
              onPressed: () {
                Navigator.of(context).pop();
                context.push(Routes.preferences);
              },
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton.secondary(label: s.ok, onPressed: () => Navigator.of(context).pop()),
        ]),
        if (learns) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton.secondary(label: s.forgetHistory, onPressed: () => _forget(context)),
        ],
      ]),
    );
  }
}
