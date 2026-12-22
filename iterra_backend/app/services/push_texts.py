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
    # One pass, so that a name or title containing "{...}" stays plain text.
    fill = lambda text: re.sub(r"\{(\w+)\}", lambda m: str(values.get(m.group(1), "")), text)  # noqa: E731
    return fill(title), fill(body)
