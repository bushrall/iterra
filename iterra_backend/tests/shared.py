"""Small builders shared by the test files."""


def same(text: str) -> dict:
    return {"en": text, "fr": text, "ar": text}


def line(label: str, value: str) -> dict:
    return {"label": same(label), "value": same(value)}


def variant(size: str | None = None, color: str | None = None, quantity: int = 1) -> dict:
    made = {"quantity": quantity}
    if size is not None:
        made["size"] = same(size)
    if color is not None:
        made["color"] = same(color)
    return made


def things(section: str, *, item: str = "", brand: str = "", size: str = "", color: str = "") -> list[dict]:
    """The details of a listing as the app writes them."""
    lines = [line("Section", section)]
    for label, value in (("Item", item), ("Brand", brand), ("Size", size), ("Color", color)):
        if value:
            lines.append(line(label, value))
    return lines
