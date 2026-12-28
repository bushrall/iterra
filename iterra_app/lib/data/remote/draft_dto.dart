import 'package:flutter/foundation.dart';

import '../../core/l10n/localized_text.dart';
import '../../features/sell/domain/sell_form_config.dart';
import '../models/listing_draft.dart';
import '../models/reference_data.dart';
import '../models/variant.dart';
import '../reference/category_catalog.dart';
import 'json_fields.dart';
import 'listing_dto.dart';

/// A draft as the account keeps it (`/me/drafts`): everything but the photos,
/// which stay on the phone until the listing is published.
class DraftDto {
  const DraftDto({required this.draft, required this.editedAt, required this.createdAt});

  /// Null when a newer app wrote something this one cannot read.
  static DraftDto? tryParse(Map<String, dynamic> json) {
    try {
      final c = json.object('content');
      final title = c.read<String>('title').trim();
      final categoryId = c.read<String>('category_id');
      final condition = c.read<String?>('condition');
      return DraftDto(
        createdAt: json.date('created_at'),
        editedAt: json.date('edited_at'),
        draft: SavedDraft(
          id: json.read<String>('id'),
          title: LocalizedText.all(title.isEmpty ? '—' : title),
          categoryId: categoryId,
          photoCount: c.read<int>('photo_count'),
          uploadFailed: false,
          description: c.read<String>('description'),
          price: switch (c.read<int?>('price')) { final p? => '$p', null => '' },
          condition: condition == null ? ItemCondition.veryGood : ListingDto.conditionFromJson(condition),
          wilayaId: c.read<String?>('wilaya_id'),
          openToOffers: c.read<bool>('open_to_offers'),
          quantity: c.read<int>('quantity'),
          variants: [
            for (final v in c.list('variants', (v) => v))
              DraftVariant(
                size: _value(categoryId, 'size', v),
                color: _value(categoryId, 'color', v),
                quantity: v.read<int>('quantity'),
              ),
          ],
          fieldValues: c.object('fields').cast<String, String>(),
          publishKey: c.read<String?>('publish_key'),
        ),
      );
    } on Object catch (e) {
      debugPrint('Iterra: a draft of the account cannot be read ($e)');
      return null;
    }
  }

  static String _value(String categoryId, String key, Map<String, dynamic> json) {
    final text = json[key];
    if (text == null) return '';
    final en = (text as Map<String, dynamic>)['en'] as String;
    return CategoryCatalog.of(categoryId).all[key]?.optionOf(en)?.en ?? en;
  }

  final SavedDraft draft;
  final DateTime editedAt;
  final DateTime createdAt;

  static Map<String, Object?> content(SavedDraft d) {
    final details = SellFormConfig.savedDetails(d);
    return {
      'category_id': d.categoryId,
      'title': d.title.en == '—' ? '' : d.title.en,
      'description': d.description,
      'price': int.tryParse(d.price),
      'condition': ListingDto.conditionToJson(d.condition),
      'wilaya_id': d.wilayaId,
      'open_to_offers': d.openToOffers,
      'quantity': d.quantity,
      'variants': [
        for (final v in d.variants) {...ListingDto.choiceToJson(CategoryCatalog.choice(d.categoryId, v)), 'quantity': v.quantity},
      ],
      'fields': {
        ...details.values,
        CategoryCatalog.sectionKey: ?details.subcategoryId,
      },
      'photo_count': d.photoCount,
      'publish_key': d.publishKey,
    };
  }
}
