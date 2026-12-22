import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/listing_draft.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../domain/sell_form_config.dart';
import '../controllers/sell_controller.dart';

/// Horizontal photo slots: cover first, remove buttons, compressed size,
/// and an "Add" slot until the limit is reached. Real photos (chosen in the
/// gallery) are shown in their slots; a photo no longer on the phone is
/// marked "Missing".
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.draft, this.error = false});
  final ListingDraft draft;
  final bool error;

  /// The photo to draw in slot [p]: the file on the phone, or the uploaded
  /// copy when the file is gone.
  static ImageProvider? imageOf(DraftPhoto p) {
    if (p.localPath case final path? when !p.missing) return FileImage(File(path));
    if (p.remoteUrl case final url?) return NetworkImage(url);
    return null;
  }

  Future<void> _add(BuildContext context, SellController sell) async {
    if (!sell.usesRealPhotos) {
      sell.addPhoto();
      return;
    }
    final issue = await sell.pickPhotos();
    if (issue != null && context.mounted) AppToast.show(context, context.stringsNow.photoIssue(issue), icon: AppIcons.warn);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final c = context.colors;
    final t = context.text;
    final sell = context.read<SellController>();
    return SizedBox(
      height: 112,
      child: ListView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, children: [
        for (var i = 0; i < draft.photos.length; i++) ...[
          SizedBox(
            width: 88,
            child: Stack(children: [
              Positioned.fill(
                child: ItemPlate(categoryId: draft.categoryId, variant: draft.photos[i].variant, borderRadius: BorderRadius.circular(AppRadius.photo), iconScale: .32, image: imageOf(draft.photos[i])),
              ),
              if (i == 0)
                PositionedDirectional(
                  start: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(color: c.selected, borderRadius: AppRadius.pillAll),
                    child: Text(s.cover, style: t.label.copyWith(color: c.onSelected)),
                  ),
                ),
              PositionedDirectional(
                end: 4,
                top: 4,
                child: Semantics(
                  button: true,
                  label: s.removePhotoLabel(i + 1),
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => sell.removePhoto(i),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(color: c.glass, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: AppIcon(AppIcons.close, size: 13, color: c.onGlass),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: c.glass, borderRadius: AppRadius.pillAll),
                  child: draft.photos[i].isLost
                      ? Text(s.photoMissing, style: t.label.copyWith(color: c.error))
                      : draft.photos[i].state == PhotoState.compressing
                          ? Text('…', style: t.label.copyWith(color: c.onGlass))
                          : NumText('${draft.photos[i].compressedKb} KB', style: t.label.copyWith(color: c.onGlass)),
                ),
              ),
            ]),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        if (draft.photos.length < SellFormConfig.maxPhotos)
          Semantics(
            button: true,
            label: s.addPhotoLabel,
            excludeSemantics: true,
            child: InkWell(
              onTap: sell.isPicking ? null : () => _add(context, sell),
              borderRadius: BorderRadius.circular(AppRadius.photo),
              child: Container(
                width: 88,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(AppRadius.photo),
                  border: Border.all(color: error ? c.error : c.line3, width: 1.5),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  AppIcon(AppIcons.camera, size: 24, color: c.textSecondary),
                  const SizedBox(height: 6),
                  Text(s.addPhoto, style: t.caption.copyWith(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
