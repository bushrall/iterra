import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/app_clock.dart';
import '../../data/models/conversation.dart';
import '../../data/models/reservation.dart';
import '../../data/repositories/user_repository.dart';
import '../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../shared/widgets/cards/info_blocks.dart';
import '../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../shared/widgets/feedback/app_toast.dart';
import '../design/ed_theme.dart';
import 'ed_buttons.dart';
import 'ed_text.dart';

/// How a reservation ended without a sale, in a sentence.
String reservationOutcome(AppStrings s, ReservationStatus status, {required bool selling}) => switch (status) {
      ReservationStatus.rejected => selling ? s.requestRejectedMine : s.requestRejectedBody,
      ReservationStatus.expired => s.requestExpiredBody,
      ReservationStatus.completed => s.reservationCompletedBody,
      _ => s.requestCancelledBody,
    };

/// The seller's two answers to a request.
class ReservationAnswer extends StatelessWidget {
  const ReservationAnswer({super.key, required this.onAccept, required this.onDecline});
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Row(children: [
      Expanded(child: EdButton(label: s.accept, height: 44, expand: true, onPressed: onAccept)),
      const SizedBox(width: 8),
      Expanded(child: EdButton(label: s.decline, height: 44, expand: true, style: EdButtonStyle.outline, onPressed: onDecline)),
    ]);
  }
}

/// Accepts or, after a question, declines the request in a conversation.
Future<void> answerReservationRequest(BuildContext context, String conversationId, {required bool accept}) async {
  final s = context.stringsNow;
  final deals = context.read<ConversationsController>();
  final name = context.read<UserRepository>().byId(deals.conversation(conversationId).userId).firstName;
  if (!accept) {
    final sure = await showConfirmSheet(context,
        title: s.declineRequestQ, message: s.declineRequestBody(name), confirmLabel: s.decline, cancelLabel: s.cancel);
    if (!sure) return;
  }
  if (!await deals.answerReservation(conversationId, accept: accept) || !context.mounted) return;
  AppToast.show(context, accept ? s.requestAccepted : s.requestDeclined, icon: accept ? AppIcons.check : AppIcons.close);
}

/// What can be done with one message: copy, edit, send again, delete for me
/// or for both. Only what the backend would accept is offered.
Future<void> showMessageActions(
  BuildContext context, {
  required String conversationId,
  required ChatMessage message,
  required ValueChanged<TextMessage> onEdit,
}) {
  final deals = context.read<ConversationsController>();
  final now = AppClock.now();
  bool still(DateTime? until) => until != null && until.isAfter(now);
  final (serverId, clientId, failed, deletable) = switch (message) {
    TextMessage() => (message.serverId, message.clientId, message.delivery == Delivery.failed, message.deletableUntil),
    PhotoMessage() => (message.serverId, message.clientId, message.delivery == Delivery.failed, message.deletableUntil),
    DeletedMessage() => (message.serverId, null, false, null),
    _ => (null, null, false, null),
  };
  final text = message is TextMessage ? message : null;
  // The messages of the demo exist on this phone only.
  if (text == null && serverId == null && !failed) return Future.value();

  Future<void> delete({required bool forEveryone}) async {
    final s = context.stringsNow;
    final sure = await showConfirmSheet(
      context,
      title: forEveryone ? s.deleteForEveryoneQ : s.deleteForMeQ,
      message: forEveryone ? s.deleteForEveryoneBody : s.deleteForMeBody,
      confirmLabel: s.deleteLabel,
      cancelLabel: s.cancel,
    );
    if (sure) await deals.deleteMessage(conversationId, serverId!, forEveryone: forEveryone);
  }

  return showAppSheet<void>(context, builder: (sheet) {
    final s = sheet.strings;
    ListRow row(AppIcons icon, String title, VoidCallback onTap, {bool destructive = false}) => ListRow(
          title: title,
          leadingIcon: icon,
          destructive: destructive,
          onTap: () {
            Navigator.of(sheet).pop();
            onTap();
          },
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: EdLabel(s.messageOptions, color: sheet.ed.c.ink3)),
      if (failed) row(AppIcons.refresh, s.sendAgain, () => deals.retryMessage(conversationId, clientId!)),
      if (text != null)
        row(AppIcons.copy, s.copyText, () {
          Clipboard.setData(ClipboardData(text: context.stringsNow.of(text.text)));
          AppToast.show(context, context.stringsNow.textCopied);
        }),
      if (text != null && still(text.editableUntil)) row(AppIcons.edit, s.editMessage, () => onEdit(text)),
      if (failed) row(AppIcons.trash, s.deleteLabel, () => deals.discardMessage(conversationId, clientId!), destructive: true),
      if (serverId != null) row(AppIcons.trash, s.deleteForMe, () => delete(forEveryone: false), destructive: true),
      if (serverId != null && still(deletable)) row(AppIcons.trash, s.deleteForEveryone, () => delete(forEveryone: true), destructive: true),
    ]);
  });
}

/// Pin, star or delete a conversation, for me only.
Future<void> showConversationActions(BuildContext context, String id) => showAppSheet<void>(context, builder: (sheet) {
      final s = sheet.strings;
      final deals = context.read<ConversationsController>();
      final conv = deals.conversation(id);
      final name = context.read<UserRepository>().byId(conv.userId).name;
      ListRow row(AppIcons icon, String title, Future<void> Function() action, {bool destructive = false}) => ListRow(
            title: title,
            leadingIcon: icon,
            destructive: destructive,
            divider: !destructive,
            onTap: () {
              Navigator.of(sheet).pop();
              action();
            },
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: EdLabel(name, color: sheet.ed.c.ink3)),
        row(AppIcons.thumbtack, conv.pinned ? s.unpinConversation : s.pinConversation, () => deals.setPinned(id, !conv.pinned)),
        row(conv.flagged ? AppIcons.starFilled : AppIcons.star, conv.flagged ? s.unstarConversation : s.starConversation, () => deals.setFlagged(id, !conv.flagged)),
        row(AppIcons.trash, s.deleteConversation, () => confirmDeleteConversation(context, id), destructive: true),
      ]);
    });

/// True once the conversation left my inbox.
Future<bool> confirmDeleteConversation(BuildContext context, String id) async {
  final s = context.stringsNow;
  final deals = context.read<ConversationsController>();
  final sure = await showConfirmSheet(context,
      title: s.deleteConversationQ, message: s.deleteConversationBody, confirmLabel: s.deleteLabel, cancelLabel: s.cancel);
  if (!sure || !await deals.deleteConversation(id)) return false;
  if (context.mounted) AppToast.show(context, s.conversationDeleted, icon: AppIcons.trash);
  return true;
}
