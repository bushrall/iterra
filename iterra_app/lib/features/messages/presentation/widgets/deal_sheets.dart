import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/app_text_field.dart';
import '../../../../shared/widgets/inputs/field_label.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../domain/meeting_slots.dart';
import '../controllers/conversations_controller.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../app/app_mode.dart';

/// Counter an incoming offer with ±100 steps and an optional note.
Future<void> showCounterSheet(BuildContext context, {required String conversationId, required OfferMessage replyingTo, required Listing listing}) =>
    showAppSheet<void>(context, builder: (_) => _CounterSheet(conversationId: conversationId, offer: replyingTo, listing: listing));

class _CounterSheet extends StatefulWidget {
  const _CounterSheet({required this.conversationId, required this.offer, required this.listing});
  final String conversationId;
  final OfferMessage offer;
  final Listing listing;

  @override
  State<_CounterSheet> createState() => _CounterSheetState();
}

class _CounterSheetState extends State<_CounterSheet> {
  /// The backend refuses amounts above the asking price.
  late final int _max = context.isLive ? widget.listing.price : 10000000;
  late int _value = _fit(widget.offer.incoming
      ? ((widget.offer.amount + widget.listing.price) / 200).round() * 100 - 200
      : ((widget.offer.amount * 1.05) / 100).round() * 100);
  final _note = TextEditingController();
  bool _sending = false;

  int _fit(int v) => v.clamp(min(100, _max), _max);

  Future<void> _send() async {
    setState(() => _sending = true);
    final sent = await context.read<ConversationsController>().sendCounter(widget.conversationId, widget.offer, _value, note: _note.text);
    if (!mounted) return;
    sent ? Navigator.of(context).pop() : setState(() => _sending = false);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(s.counteroffer, style: t.title2),
      const SizedBox(height: 4),
      Text(s.theirOffer(Formatters.amount(widget.offer.amount), Formatters.amount(widget.listing.price)), style: t.small),
      const SizedBox(height: 22),
      Semantics(liveRegion: true, child: Center(child: PriceText.large(_value, size: 56))),
      const SizedBox(height: AppSpacing.sm),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        AppIconButton(icon: AppIcons.minus, semanticLabel: s.decrease100, onPressed: () => setState(() => _value = _fit(_value - 100))),
        const SizedBox(width: AppSpacing.sm),
        AppIconButton(icon: AppIcons.plus, semanticLabel: s.increase100, onPressed: () => setState(() => _value = _fit(_value + 100))),
      ]),
      const SizedBox(height: AppSpacing.lg),
      AppTextField(controller: _note, placeholder: s.addNote, semanticLabel: s.addNote),
      const SizedBox(height: AppSpacing.lg),
      AppButton.commit(
        label: s.sendCounter,
        expand: true,
        loading: _sending,
        onPressed: _send,
      ),
    ]);
  }
}

/// Suggest a public meeting place and time.
Future<void> showMeetingSheet(BuildContext context, {required String conversationId}) =>
    showAppSheet<void>(
      context,
      builder: (_) => context.read<ConversationsController>().freeMeetingPlaces
          ? _FreeMeetingSheet(conversationId: conversationId)
          : _MeetingSheet(conversationId: conversationId),
    );

/// The live app: any public place, in the next seven days.
class _FreeMeetingSheet extends StatefulWidget {
  const _FreeMeetingSheet({required this.conversationId});
  final String conversationId;

  @override
  State<_FreeMeetingSheet> createState() => _FreeMeetingSheetState();
}

class _FreeMeetingSheetState extends State<_FreeMeetingSheet> {
  static const _days = 7;
  static const _maxPlace = 120;

  final _place = TextEditingController();
  final DateTime _today = AppClock.now();
  int _day = 1;
  TimeOfDay _time = const TimeOfDay(hour: 17, minute: 0);
  String? _placeError;
  bool _sending = false;

  DateTime get _at => DateTime(_today.year, _today.month, _today.day + _day, _time.hour, _time.minute);
  bool get _past => !_at.isAfter(AppClock.now());

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null && mounted) setState(() => _time = t);
  }

  Future<void> _send() async {
    final place = _place.text.trim();
    if (place.length < 3) return setState(() => _placeError = context.stringsNow.meetingPlaceError);
    setState(() => _sending = true);
    final sent = await context.read<ConversationsController>().suggestMeetingAt(widget.conversationId, place, _at);
    if (!mounted) return;
    sent ? Navigator.of(context).pop() : setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(s.suggestAMeeting, style: t.title2),
      const SizedBox(height: 4),
      Text(s.meetingRules, style: t.small),
      const SizedBox(height: AppSpacing.lg),
      AppTextField(
        label: s.meetingPlace,
        controller: _place,
        placeholder: s.meetingPlaceHint,
        prefixIcon: AppIcons.pin,
        maxLength: _maxPlace,
        errorText: _placeError,
        onChanged: (_) => setState(() => _placeError = null),
      ),
      const SizedBox(height: AppSpacing.lg),
      FieldLabel(s.chooseDay),
      const SizedBox(height: AppSpacing.sm),
      ChipWrap(children: [
        for (var i = 0; i < _days; i++)
          AppChip(
            label: s.dayLabel(DateTime(_today.year, _today.month, _today.day + i), _today),
            selected: i == _day,
            onTap: () => setState(() => _day = i),
          ),
      ]),
      const SizedBox(height: AppSpacing.lg),
      ListRow(
        title: s.chooseTime,
        subtitle: Formatters.clock(_at),
        leadingIcon: AppIcons.clock,
        divider: false,
        onTap: _pickTime,
      ),
      if (_past) Text(s.meetingInPast, style: t.caption.copyWith(color: context.colors.error)),
      const SizedBox(height: AppSpacing.lg),
      AppButton.primary(label: s.sendSuggestion, expand: true, loading: _sending, onPressed: _past ? null : _send),
    ]);
  }
}

class _MeetingSheet extends StatefulWidget {
  const _MeetingSheet({required this.conversationId});
  final String conversationId;

  @override
  State<_MeetingSheet> createState() => _MeetingSheetState();
}

class _MeetingSheetState extends State<_MeetingSheet> {
  int _place = 0;
  int _when = MeetingSlots.defaultIndex;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final times = [s.today18, s.thu17, s.sat11];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(s.suggestAMeeting, style: t.title2),
      const SizedBox(height: 4),
      Text(s.meetingBody, style: t.small),
      const SizedBox(height: AppSpacing.sm),
      for (var i = 0; i < places.length; i++)
        Semantics(
          selected: i == _place,
          inMutuallyExclusiveGroup: true,
          child: ListRow(
            title: context.loc(places[i].name),
            subtitle: '${context.loc(places[i].note)} · ${places[i].distance}',
            leading: AppRadio(selected: i == _place),
            onTap: () => setState(() => _place = i),
          ),
        ),
      const SizedBox(height: AppSpacing.lg),
      FieldLabel(s.when),
      const SizedBox(height: AppSpacing.sm),
      ChipWrap(children: [
        for (var i = 0; i < times.length; i++) AppChip(label: times[i], selected: i == _when, onTap: () => setState(() => _when = i)),
      ]),
      const SizedBox(height: AppSpacing.xxl),
      AppButton.primary(
        label: s.sendSuggestion,
        expand: true,
        onPressed: () {
          context.read<ConversationsController>().suggestMeeting(widget.conversationId, _place, at: MeetingSlots.resolve(_when));
          Navigator.of(context).pop();
        },
      ),
    ]);
  }
}
