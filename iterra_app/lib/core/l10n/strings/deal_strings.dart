import '../app_strings.dart';

/// Reservation requests, changes to messages, and the organised inbox.
extension DealStrings on AppStrings {
  // ── reservations ──
  String get requestReservation => t('Request to reserve', 'Demander à réserver', 'اطلب الحجز');
  String get requestSent => t('Request sent to the seller', 'Demande envoyée au vendeur', 'أُرسل الطلب إلى البائع');
  String get statusRequested => t('Requested', 'Demandé', 'مطلوب');
  String get statusConfirmed => t('Confirmed', 'Confirmée', 'مؤكد');
  String get statusRejected => t('Rejected', 'Refusée', 'مرفوض');
  String get statusCompleted => t('Completed', 'Terminée', 'مكتمل');
  String get pendingApproval => t('Pending *seller approval*', 'En attente de *l’accord du vendeur*', 'بانتظار *موافقة البائع*');
  /// [when] is written by `relativeDayTime` ("tomorrow 18:00").
  String pendingApprovalBody(String when) => t('The seller can answer until $when. Until they accept, the item stays available to others.',
      'Le vendeur peut répondre jusqu’à $when. Tant qu’il n’a pas accepté, l’objet reste disponible pour les autres.', 'يمكن للبائع الرد حتى $when. يبقى الغرض متاحًا للآخرين إلى أن يقبل.');
  String wantsToReserve(String name) => t('$name wants to *reserve this item*', '$name souhaite *réserver cet objet*', 'يريد $name *حجز هذا الغرض*');
  String answerBefore(String when) => t('Answer before $when. If you accept, the item is held for 24 h and the other requests are declined.',
      'Réponds avant $when. Si tu acceptes, l’objet est réservé 24 h et les autres demandes sont refusées.', 'أجب قبل $when. إذا قبلت، يُحجز الغرض لمدة 24 ساعة وتُرفض الطلبات الأخرى.');
  String get withdrawRequest => t('Withdraw request', 'Retirer la demande', 'اسحب الطلب');
  String get withdrawRequestQ => t('Withdraw your request?', 'Retirer ta demande ?', 'هل تسحب طلبك؟');
  String get withdrawRequestBody => t('The seller is told. You can ask again later.', 'Le vendeur est prévenu. Tu pourras redemander plus tard.', 'يُبلَّغ البائع. يمكنك الطلب مجددًا لاحقًا.');
  String get requestWithdrawn => t('Request withdrawn', 'Demande retirée', 'سُحب الطلب');
  String get requestAccepted => t('Reservation confirmed', 'Réservation confirmée', 'تم تأكيد الحجز');
  String get requestDeclined => t('Request declined', 'Demande refusée', 'رُفض الطلب');
  String get declineRequestQ => t('Decline this request?', 'Refuser cette demande ?', 'هل ترفض هذا الطلب؟');
  String declineRequestBody(String name) => t('$name is told. The item stays available.', '$name est prévenu·e. L’objet reste disponible.', 'يُبلَّغ $name. يبقى الغرض متاحًا.');
  String get requestRejectedBody => t('The seller declined this request.', 'Le vendeur a refusé cette demande.', 'رفض البائع هذا الطلب.');
  String get requestRejectedMine => t('You declined this request.', 'Tu as refusé cette demande.', 'لقد رفضت هذا الطلب.');
  String get requestCancelledBody => t('This reservation was cancelled.', 'Cette réservation a été annulée.', 'أُلغي هذا الحجز.');
  String get requestExpiredBody => t('The time ran out for this reservation.', 'Le délai de cette réservation est dépassé.', 'انتهت مدة هذا الحجز.');
  String get reservationCompletedBody => t('The item was handed over.', 'L’objet a été remis.', 'سُلّم الغرض.');

  String get requestsTitle => t('Reservation *requests*', 'Demandes de *réservation*', 'طلبات *الحجز*');
  String get requestsBody => t('People who want one of your items. Nothing is reserved until you accept.', 'Les personnes intéressées par tes objets. Rien n’est réservé sans ton accord.', 'أشخاص يريدون أحد أغراضك. لا يُحجز شيء قبل موافقتك.');
  String get requestsRow => t('Reservation requests', 'Demandes de réservation', 'طلبات الحجز');
  String requestsToAnswerCount(int n) => t(n == 1 ? '1 to answer' : '$n to answer', '$n à traiter', '$n بانتظار ردك');
  String get toAnswer => t('To answer', 'À traiter', 'بانتظار ردك');
  String get confirmedReservations => t('Confirmed', 'Confirmées', 'مؤكدة');
  String get pastReservations => t('Past', 'Passées', 'سابقة');
  String get awaitingSeller => t('Waiting for the seller', 'En attente du vendeur', 'بانتظار البائع');
  String get heldForYou => t('Held for you', 'Réservé pour toi', 'محجوز لك');
  String get noRequests => t('No requests *for now.*', 'Aucune demande *pour l’instant.*', 'لا طلبات *حاليًا.*');
  String get noRequestsBody => t('When somebody asks to reserve one of your items, you accept or decline it here.', 'Quand quelqu’un demande à réserver un de tes objets, tu acceptes ou refuses ici.', 'عندما يطلب أحدهم حجز أحد أغراضك، تقبل الطلب أو ترفضه هنا.');
  String get requestDate => t('Requested', 'Demandée le', 'تاريخ الطلب');
  String get answerUntil => t('Answer before', 'Répondre avant', 'الرد قبل');

  // ── messages ──
  String get edited => t('Edited', 'Modifié', 'مُعدّلة');
  String get messageOptions => t('Message options', 'Options du message', 'خيارات الرسالة');
  String get editMessage => t('Edit', 'Modifier', 'تعديل');
  String get editingMessage => t('Editing your message', 'Modification du message', 'تعديل رسالتك');
  String get copyText => t('Copy text', 'Copier le texte', 'نسخ النص');
  String get textCopied => t('Text copied', 'Texte copié', 'نُسخ النص');
  String get deleteForMe => t('Delete for me', 'Supprimer pour moi', 'حذف لدي');
  String get deleteForEveryone => t('Delete for everyone', 'Supprimer pour tous', 'حذف لدى الجميع');
  String get deleteForMeQ => t('Delete this message for you?', 'Supprimer ce message pour toi ?', 'هل تحذف هذه الرسالة لديك؟');
  String get deleteForMeBody => t('The other person keeps their copy.', 'L’autre personne garde sa copie.', 'يحتفظ الطرف الآخر بنسخته.');
  String get deleteForEveryoneQ => t('Delete this message for everyone?', 'Supprimer ce message pour tous ?', 'هل تحذف هذه الرسالة لدى الجميع؟');
  String get deleteForEveryoneBody => t('Both of you will see that a message was deleted. This cannot be undone.', 'Vous verrez tous les deux qu’un message a été supprimé. C’est définitif.', 'سيرى كلاكما أن رسالة حُذفت. لا يمكن التراجع عن ذلك.');
  String get deleteLabel => t('Delete', 'Supprimer', 'حذف');
  String get sendAgain => t('Send again', 'Renvoyer', 'أعد الإرسال');
  String get emptyConversation => t('Say hello, or ask about the item.', 'Dis bonjour, ou pose une question sur l’objet.', 'ألقِ التحية أو اسأل عن الغرض.');
  String get conversationGone => t('This conversation is no longer available', 'Cette discussion n’est plus disponible', 'لم تعد هذه المحادثة متاحة');
  String get conversationFailed => t('The messages could not be loaded.', 'Les messages n’ont pas pu être chargés.', 'تعذّر تحميل الرسائل.');

  // ── inbox ──
  String get tabFlagged => t('Starred', 'Suivis', 'المميّزة');
  String get pinConversation => t('Pin to the top', 'Épingler en haut', 'تثبيت في الأعلى');
  String get unpinConversation => t('Unpin', 'Désépingler', 'إلغاء التثبيت');
  String get pinnedLabel => t('Pinned', 'Épinglé', 'مثبّتة');
  String get starConversation => t('Star', 'Suivre', 'تمييز');
  String get unstarConversation => t('Remove star', 'Ne plus suivre', 'إزالة التمييز');
  String get starredLabel => t('Starred', 'Suivi', 'مميّزة');
  String get conversationOptions => t('Conversation options', 'Options de la discussion', 'خيارات المحادثة');
  String get deleteConversation => t('Delete conversation', 'Supprimer la discussion', 'حذف المحادثة');
  String get deleteConversationQ => t('Delete this conversation?', 'Supprimer cette discussion ?', 'هل تحذف هذه المحادثة؟');
  String get deleteConversationBody => t('It leaves your inbox and its messages do not come back. The other person keeps theirs. A new message from them opens it again.',
      'Elle quitte ta messagerie et ses messages ne reviennent pas. L’autre personne garde les siens. Un nouveau message de sa part la rouvre.', 'تختفي من بريدك ولا تعود رسائلها. يحتفظ الطرف الآخر برسائله. تفتحها رسالة جديدة منه من جديد.');
  String get conversationDeleted => t('Conversation deleted', 'Discussion supprimée', 'حُذفت المحادثة');
  String get noStarred => t('Nothing *starred.*', 'Rien *de suivi.*', 'لا شيء *مميّز.*');
  String get noStarredBody => t('Hold a conversation to star it and find it here.', 'Appuie longuement sur une discussion pour la suivre et la retrouver ici.', 'اضغط مطولًا على محادثة لتمييزها والعثور عليها هنا.');
  String get noConversationFound => t('No conversation *matches.*', 'Aucune discussion *trouvée.*', 'لا محادثة *مطابقة.*');
  String get noConversationFoundBody => t('Try a name, an item or a word from the last message.', 'Essaie un nom, un objet ou un mot du dernier message.', 'جرّب اسمًا أو غرضًا أو كلمة من آخر رسالة.');
}
