"""What a person is told when a moderator decides something about them, by
email. The app writes its own texts from the same codes."""

from html import escape

_RULES: dict[str, dict[str, str]] = {
    "prohibited": {
        "en": "items that may not be sold on Iterra",
        "fr": "les objets qui ne peuvent pas être vendus sur Iterra",
        "ar": "الأغراض الممنوع بيعها على Iterra",
    },
    "misleading": {
        "en": "listings that describe an item wrongly",
        "fr": "les annonces qui décrivent mal un objet",
        "ar": "الإعلانات التي تصف الغرض بشكل غير صحيح",
    },
    "fraud": {"en": "fraud and unsafe payments", "fr": "la fraude et les paiements à risque", "ar": "الاحتيال والدفع غير الآمن"},
    "harassment": {
        "en": "respect between members",
        "fr": "le respect entre les membres",
        "ar": "الاحترام بين الأعضاء",
    },
    "impersonation": {
        "en": "pretending to be somebody else",
        "fr": "l’usurpation d’identité",
        "ar": "انتحال شخصية الغير",
    },
    "spam": {"en": "repeated or unwanted content", "fr": "les contenus répétés ou indésirables", "ar": "المحتوى المكرر أو غير المرغوب فيه"},
    "inappropriate": {"en": "inappropriate content", "fr": "les contenus inappropriés", "ar": "المحتوى غير اللائق"},
    "other": {"en": "the use of Iterra", "fr": "l’utilisation d’Iterra", "ar": "استخدام Iterra"},
}

# kind: {language: (subject, what happened)}
_TEXTS: dict[str, dict[str, tuple[str, str]]] = {
    "account_warning": {
        "en": ("A warning about your Iterra account", "We looked into your recent activity on Iterra and found that it did not follow our rules."),
        "fr": ("Avertissement sur ton compte Iterra", "Nous avons examiné ton activité récente sur Iterra : elle ne respecte pas nos règles."),
        "ar": ("تحذير بخصوص حسابك في Iterra", "راجعنا نشاطك الأخير على Iterra ووجدنا أنه لا يحترم قواعدنا."),
    },
    "listing_taken_down": {
        "en": ("Your listing was removed", "Your listing “{title}” was removed after a review, because it does not follow our rules."),
        "fr": ("Ton annonce a été retirée", "Ton annonce « {title} » a été retirée après examen, car elle ne respecte pas nos règles."),
        "ar": ("تمت إزالة إعلانك", "أُزيل إعلانك «{title}» بعد المراجعة لأنه لا يحترم قواعدنا."),
    },
    "account_restricted": {
        "en": ("Your Iterra account is limited", "After a review, your account is limited until {until}: you can sign in and browse, but not publish, write or reserve."),
        "fr": ("Ton compte Iterra est limité", "Après examen, ton compte est limité jusqu’au {until} : tu peux te connecter et parcourir les annonces, mais ni publier, ni écrire, ni réserver."),
        "ar": ("حسابك في Iterra مقيّد", "بعد المراجعة، حسابك مقيّد حتى {until}: يمكنك الدخول والتصفح، دون النشر أو المراسلة أو الحجز."),
    },
    "account_suspended": {
        "en": ("Your Iterra account is suspended", "After a review, your account is suspended until {until}. You cannot sign in, and your listings are hidden."),
        "fr": ("Ton compte Iterra est suspendu", "Après examen, ton compte est suspendu jusqu’au {until}. Tu ne peux pas te connecter et tes annonces sont masquées."),
        "ar": ("تم تعليق حسابك في Iterra", "بعد المراجعة، حسابك معلّق حتى {until}. لا يمكنك الدخول وإعلاناتك مخفية."),
    },
    "account_disabled": {
        "en": ("Your Iterra account is disabled", "After a review, your account was disabled for a serious breach of our rules. You can no longer sign in."),
        "fr": ("Ton compte Iterra est désactivé", "Après examen, ton compte a été désactivé pour un manquement grave à nos règles. Tu ne peux plus te connecter."),
        "ar": ("تم تعطيل حسابك في Iterra", "بعد المراجعة، تم تعطيل حسابك بسبب مخالفة جسيمة لقواعدنا. لم يعد بإمكانك الدخول."),
    },
    "account_reinstated": {
        "en": ("Your Iterra account is active again", "You can use Iterra as before."),
        "fr": ("Ton compte Iterra est de nouveau actif", "Tu peux utiliser Iterra comme avant."),
        "ar": ("عاد حسابك في Iterra نشطًا", "يمكنك استخدام Iterra كما في السابق."),
    },
    "appeal_rejected": {
        "en": ("Our answer to your appeal", "We looked at your case again. The decision stays as it is."),
        "fr": ("Notre réponse à ton recours", "Nous avons réexaminé ton cas. La décision est maintenue."),
        "ar": ("ردّنا على تظلّمك", "أعدنا دراسة حالتك. يبقى القرار كما هو."),
    },
    "appeal_accepted": {
        "en": ("Our answer to your appeal", "We looked at your case again and took the decision back."),
        "fr": ("Notre réponse à ton recours", "Nous avons réexaminé ton cas et annulé la décision."),
        "ar": ("ردّنا على تظلّمك", "أعدنا دراسة حالتك وألغينا القرار."),
    },
}  # fmt: skip

_RULE = {"en": "The rule concerned: {rule}.", "fr": "Règle concernée : {rule}.", "ar": "القاعدة المعنية: {rule}."}
_APPEAL = {
    "en": "If you think this is a mistake, you can appeal in the app within {days} days: open the notification or, if you cannot sign in, the message shown when you try to.",
    "fr": "Si tu penses que c’est une erreur, tu peux déposer un recours dans l’application pendant {days} jours : ouvre la notification ou, si tu ne peux pas te connecter, le message affiché à la connexion.",
    "ar": "إذا كنت ترى أن هذا خطأ، يمكنك تقديم تظلّم في التطبيق خلال {days} يومًا: افتح الإشعار، أو الرسالة التي تظهر عند محاولة الدخول إن تعذّر عليك ذلك.",
}
CAN_APPEAL = ("account_warning", "listing_taken_down", "account_restricted", "account_suspended", "account_disabled")


def notice_email(kind: str, language: str, *, reason: str, days: int, title: str = "", until: str = "", answer: str = "") -> dict[str, str]:
    """Keyword arguments of EmailSender.send."""
    language = language if language in ("en", "fr", "ar") else "en"
    subject, what = _TEXTS[kind][language]
    lines = [what.format(title=title, until=until)]
    if kind in CAN_APPEAL:
        lines.append(_RULE[language].format(rule=_RULES.get(reason, _RULES["other"])[language]))
        lines.append(_APPEAL[language].format(days=days))
    if answer:
        lines.append(answer)
    direction = "rtl" if language == "ar" else "ltr"
    html = (
        f'<div dir="{direction}" style="font-family:Georgia,serif;color:#1c1a17;max-width:440px;margin:0 auto;padding:32px 16px">'
        '<p style="font-size:22px;margin:0 0 24px">Iterra</p>'
        + "".join(f'<p style="font-size:16px;margin:0 0 16px">{escape(line)}</p>' for line in lines)
        + "</div>"
    )
    return {"subject": subject, "text": "\n\n".join(lines) + "\n", "html": html}
