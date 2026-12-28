"""Texts of the push notifications, in the language of the person who gets them.

The phone shows these while the app is closed, on the lock screen included.
They therefore name the person and the item, never the content of a message,
the meeting place or the handover code. Inside the app, the notification
centre writes its own texts from `kind` and `params`.
"""

import re

# kind: {language: (title, body)}
TEXTS: dict[str, dict[str, tuple[str, str]]] = {
    "message": {
        "en": ("{name}", "New message about {title}"),
        "fr": ("{name}", "Nouveau message à propos de {title}"),
        "ar": ("{name}", "رسالة جديدة بخصوص {title}"),
    },
    "offer_received": {
        "en": ("New offer: {amount} DZD", "{name} made an offer for {title}"),
        "fr": ("Nouvelle offre : {amount} DZD", "{name} a fait une offre pour {title}"),
        "ar": ("عرض جديد: {amount} دج", "قدّم {name} عرضًا على {title}"),
    },
    "offer_countered": {
        "en": ("Counteroffer: {amount} DZD", "{name} suggests another price for {title}"),
        "fr": ("Contre-offre : {amount} DZD", "{name} propose un autre prix pour {title}"),
        "ar": ("عرض مضاد: {amount} دج", "يقترح {name} سعرًا آخر لـ {title}"),
    },
    "offer_accepted": {
        "en": ("Offer accepted", "{name} accepted {amount} DZD for {title}"),
        "fr": ("Offre acceptée", "{name} a accepté {amount} DZD pour {title}"),
        "ar": ("تم قبول العرض", "قبل {name} مبلغ {amount} دج مقابل {title}"),
    },
    "offer_declined": {
        "en": ("Offer declined", "{name} declined {amount} DZD for {title}"),
        "fr": ("Offre refusée", "{name} a refusé {amount} DZD pour {title}"),
        "ar": ("تم رفض العرض", "رفض {name} مبلغ {amount} دج مقابل {title}"),
    },
    "offer_withdrawn": {
        "en": ("Offer withdrawn", "{name} withdrew the offer for {title}"),
        "fr": ("Offre retirée", "{name} a retiré son offre pour {title}"),
        "ar": ("تم سحب العرض", "سحب {name} عرضه على {title}"),
    },
    "offer_expired": {
        "en": ("Offer expired", "Your offer for {title} got no answer in time"),
        "fr": ("Offre expirée", "Ton offre pour {title} est restée sans réponse"),
        "ar": ("انتهت مدة العرض", "لم يتلقَّ عرضك على {title} ردًا في الوقت المحدد"),
    },
    "reservation_requested": {
        "en": ("Reservation request", "{name} would like to reserve {title}"),
        "fr": ("Demande de réservation", "{name} souhaite réserver {title}"),
        "ar": ("طلب حجز", "يرغب {name} في حجز {title}"),
    },
    "reservation_request_cancelled": {
        "en": ("Request withdrawn", "{name} no longer asks to reserve {title}"),
        "fr": ("Demande retirée", "{name} ne souhaite plus réserver {title}"),
        "ar": ("تم سحب الطلب", "لم يعد {name} يطلب حجز {title}"),
    },
    "reservation_confirmed": {
        "en": ("Reservation confirmed", "{name} is keeping {title} for you"),
        "fr": ("Réservation confirmée", "{name} te garde {title}"),
        "ar": ("تم تأكيد الحجز", "يحتفظ {name} لك بـ {title}"),
    },
    "reservation_rejected": {
        "en": ("Reservation declined", "{name} declined your request for {title}"),
        "fr": ("Réservation refusée", "{name} a refusé ta demande pour {title}"),
        "ar": ("تم رفض الحجز", "رفض {name} طلبك بخصوص {title}"),
    },
    "reservation_unavailable": {
        "en": ("Item no longer free", "{title} is not available any more"),
        "fr": ("Objet indisponible", "{title} n’est plus disponible"),
        "ar": ("الغرض غير متاح", "لم يعد {title} متاحًا"),
    },
    "reservation_not_enough": {
        "en": ("Not enough left", "Fewer units of {title} are left than you asked for"),
        "fr": ("Stock insuffisant", "Il reste moins d’unités de {title} que demandé"),
        "ar": ("الكمية غير كافية", "بقي من {title} أقل مما طلبت"),
    },
    "reservation_request_expired": {
        "en": ("Request expired", "The seller did not answer your request for {title} in time"),
        "fr": ("Demande expirée", "Le vendeur n’a pas répondu à temps à ta demande pour {title}"),
        "ar": ("انتهت مدة الطلب", "لم يرد البائع في الوقت المحدد على طلبك بخصوص {title}"),
    },
    "report_updated": {
        "en": ("Your report was reviewed", "Thank you. Our team has finished looking into it."),
        "fr": ("Ton signalement a été examiné", "Merci. Notre équipe a terminé son examen."),
        "ar": ("تمت مراجعة بلاغك", "شكرًا لك. أنهى فريقنا دراسته."),
    },
    "account_warning": {
        "en": ("A warning about your account", "Open Iterra to read the community rules"),
        "fr": ("Avertissement sur ton compte", "Ouvre Iterra pour relire les règles de la communauté"),
        "ar": ("تحذير بخصوص حسابك", "افتح Iterra لقراءة قواعد المجتمع"),
    },
    "account_restricted": {
        "en": ("Your account is limited", "You cannot publish or write for now"),
        "fr": ("Ton compte est limité", "Tu ne peux ni publier ni écrire pour le moment"),
        "ar": ("حسابك مقيّد", "لا يمكنك النشر أو المراسلة حاليًا"),
    },
    "account_reinstated": {
        "en": ("Your account is active again", "You can publish and write again"),
        "fr": ("Ton compte est de nouveau actif", "Tu peux à nouveau publier et écrire"),
        "ar": ("عاد حسابك نشطًا", "يمكنك النشر والمراسلة من جديد"),
    },
    "listing_taken_down": {
        "en": ("Listing removed", "{title} was removed because it does not follow our rules"),
        "fr": ("Annonce retirée", "{title} a été retirée car elle ne respecte pas nos règles"),
        "ar": ("تمت إزالة الإعلان", "أُزيل {title} لأنه لا يحترم قواعدنا"),
    },
    "listing_restored": {
        "en": ("Listing back online", "{title} is visible again"),
        "fr": ("Annonce rétablie", "{title} est de nouveau visible"),
        "ar": ("عاد الإعلان", "أصبح {title} مرئيًا من جديد"),
    },
    "account_suspended": {
        "en": ("Your account is suspended", "Open Iterra to know why"),
        "fr": ("Ton compte est suspendu", "Ouvre Iterra pour savoir pourquoi"),
        "ar": ("تم تعليق حسابك", "افتح Iterra لمعرفة السبب"),
    },
    "account_disabled": {
        "en": ("Your account is disabled", "Open Iterra to know why"),
        "fr": ("Ton compte est désactivé", "Ouvre Iterra pour savoir pourquoi"),
        "ar": ("تم تعطيل حسابك", "افتح Iterra لمعرفة السبب"),
    },
    "appeal_accepted": {
        "en": ("Your appeal was accepted", "The decision was taken back"),
        "fr": ("Ton recours est accepté", "La décision est annulée"),
        "ar": ("تم قبول تظلّمك", "أُلغي القرار"),
    },
    "appeal_rejected": {
        "en": ("Answer to your appeal", "The decision stays as it is"),
        "fr": ("Réponse à ton recours", "La décision est maintenue"),
        "ar": ("رد على تظلّمك", "يبقى القرار كما هو"),
    },
    "appeal_received": {
        "en": ("New appeal", "Somebody asks for a decision to be looked at again"),
        "fr": ("Nouveau recours", "Quelqu’un demande le réexamen d’une décision"),
        "ar": ("تظلّم جديد", "يطلب أحدهم إعادة النظر في قرار"),
    },
    "reservation_created": {
        "en": ("Item reserved", "{name} reserved {title}"),
        "fr": ("Article réservé", "{name} a réservé {title}"),
        "ar": ("تم حجز الغرض", "حجز {name} {title}"),
    },
    "reservation_cancelled": {
        "en": ("Reservation cancelled", "{name} cancelled the reservation of {title}"),
        "fr": ("Réservation annulée", "{name} a annulé la réservation de {title}"),
        "ar": ("تم إلغاء الحجز", "ألغى {name} حجز {title}"),
    },
    "reservation_expired": {
        "en": ("Reservation expired", "{title} is available again"),
        "fr": ("Réservation expirée", "{title} est de nouveau disponible"),
        "ar": ("انتهت مدة الحجز", "{title} متاح من جديد"),
    },
    "meeting_suggested": {
        "en": ("Meeting suggested", "{name} suggests a meeting for {title}"),
        "fr": ("Rendez-vous proposé", "{name} propose un rendez-vous pour {title}"),
        "ar": ("اقتراح موعد", "يقترح {name} موعدًا بخصوص {title}"),
    },
    "meeting_agreed": {
        "en": ("Meeting agreed", "{name} agreed to the meeting for {title}"),
        "fr": ("Rendez-vous convenu", "{name} a accepté le rendez-vous pour {title}"),
        "ar": ("تم الاتفاق على الموعد", "وافق {name} على الموعد بخصوص {title}"),
    },
    "meeting_declined": {
        "en": ("Meeting declined", "{name} cannot make the meeting for {title}"),
        "fr": ("Rendez-vous refusé", "{name} n’est pas disponible pour {title}"),
        "ar": ("تم رفض الموعد", "لا يناسب الموعد {name} بخصوص {title}"),
    },
    "handover_completed": {
        "en": ("Handover confirmed", "{title} changed hands. Leave a review."),
        "fr": ("Remise confirmée", "{title} a changé de mains. Laisse un avis."),
        "ar": ("تم تأكيد التسليم", "انتقل {title} إلى صاحبه الجديد. اترك تقييمًا."),
    },
    "review_received": {
        "en": ("New review", "{name} left you a review about {title}"),
        "fr": ("Nouvel avis", "{name} t’a laissé un avis sur {title}"),
        "ar": ("تقييم جديد", "ترك لك {name} تقييمًا بخصوص {title}"),
    },
    "price_drop": {
        "en": ("Price drop", "{title} is now {amount} DZD"),
        "fr": ("Baisse de prix", "{title} est maintenant à {amount} DZD"),
        "ar": ("انخفاض السعر", "أصبح سعر {title} الآن {amount} دج"),
    },
}


def push_text(kind: str, language: str, params: dict) -> tuple[str, str]:
    title, body = TEXTS[kind].get(language) or TEXTS[kind]["en"]
    values = {**params}
    if "amount" in values:
        values["amount"] = f"{values['amount']:,}".replace(",", "\u202f")
    if variant := values.get("variant"):  # "Linen shirt (M · Black)"
        chosen = [t.get(language) or t["en"] for t in (variant.get("size"), variant.get("color")) if t]
        values["title"] = f"{values.get('title', '')} ({' · '.join(chosen)})"
    # One pass, so that a name or title containing "{...}" stays plain text.
    fill = lambda text: re.sub(r"\{(\w+)\}", lambda m: str(values.get(m.group(1), "")), text)  # noqa: E731
    return fill(title), fill(body)
