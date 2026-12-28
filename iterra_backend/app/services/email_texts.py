"""Texts of the emails, in the language of the account."""

from html import escape

# purpose: {language: (subject, first line, after the code)}
_TEXTS: dict[str, dict[str, tuple[str, str, str]]] = {
    "verify": {
        "en": (
            "{code} is your Iterra code",
            "Type this code in the app to confirm your email address:",
            "It works for {minutes} minutes. If you did not create an Iterra account, ignore this email.",
        ),
        "fr": (
            "{code} est ton code Iterra",
            "Saisis ce code dans l’application pour confirmer ton adresse e-mail :",
            "Il est valable {minutes} minutes. Si tu n’as pas créé de compte Iterra, ignore cet e-mail.",
        ),
        "ar": (
            "{code} هو رمزك في Iterra",
            "أدخل هذا الرمز في التطبيق لتأكيد بريدك الإلكتروني:",
            "الرمز صالح لمدة {minutes} دقيقة. إذا لم تنشئ حسابًا في Iterra فتجاهل هذه الرسالة.",
        ),
    },
    "reset": {
        "en": (
            "{code} resets your Iterra password",
            "Type this code in the app to choose a new password:",
            "It works for {minutes} minutes. If you did not ask for it, ignore this email: your password has not changed.",
        ),
        "fr": (
            "{code} pour changer ton mot de passe Iterra",
            "Saisis ce code dans l’application pour choisir un nouveau mot de passe :",
            "Il est valable {minutes} minutes. Si tu n’as rien demandé, ignore cet e-mail : ton mot de passe n’a pas changé.",
        ),
        "ar": (
            "{code} لتغيير كلمة مرور Iterra",
            "أدخل هذا الرمز في التطبيق لاختيار كلمة مرور جديدة:",
            "الرمز صالح لمدة {minutes} دقيقة. إذا لم تطلبه فتجاهل هذه الرسالة: كلمة مرورك لم تتغير.",
        ),
    },
}


def code_email(purpose: str, language: str, code: str, minutes: int) -> dict[str, str]:
    """Keyword arguments of EmailSender.send."""
    subject, before, after = (
        t.format(code=code, minutes=minutes) for t in (_TEXTS[purpose].get(language) or _TEXTS[purpose]["en"])
    )
    direction = "rtl" if language == "ar" else "ltr"
    html = (
        f'<div dir="{direction}" style="font-family:Georgia,serif;color:#1c1a17;max-width:440px;margin:0 auto;padding:32px 16px">'
        '<p style="font-size:22px;margin:0 0 24px">Iterra</p>'
        f'<p style="font-size:16px;margin:0 0 16px">{escape(before)}</p>'
        f'<p dir="ltr" style="font:600 32px/1.2 monospace;letter-spacing:6px;margin:0 0 16px">{code}</p>'
        f'<p style="font-size:14px;color:#6b655c;margin:0">{escape(after)}</p></div>'
    )
    return {"subject": subject, "text": f"{before}\n\n{code}\n\n{after}\n", "html": html}
