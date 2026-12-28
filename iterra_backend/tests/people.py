"""Two or more people using the API side by side, each on their own phone."""

from sqlalchemy import text

from tests.conftest import PASSWORD


class Person:
    """One signed-in phone. Shares the server (and its database) with the others."""

    def __init__(self, client, name: str) -> None:
        self._client = client
        self.name = name
        self.email = f"{name.lower()}@example.test"
        answer = client.post(
            "/auth/register",
            json={"email": self.email, "password": PASSWORD, "display_name": name},
            headers={"Authorization": ""},
        )
        assert answer.status_code == 201, answer.text
        self.token = answer.json()["token"]
        self.id = answer.json()["user"]["id"]
        self.everyone = client.__dict__.setdefault("people", {})
        self.everyone[self.id] = self

    def call(self, method: str, path: str, **kwargs):
        headers = {"Authorization": f"Bearer {self.token}", **kwargs.pop("headers", {})}
        return self._client.request(method, path, headers=headers, **kwargs)

    def get(self, path, **kw):
        return self.call("GET", path, **kw)

    def post(self, path, json=None, **kw):
        return self.call("POST", path, json=json, **kw)

    def ok(self, method: str, path: str, json=None, **kw):
        answer = self.call(method, path, json=json, **kw)
        assert answer.is_success, f"{method} {path}: {answer.status_code} {answer.text}"
        return answer.json() if answer.content else None

    # ---- Shortcuts ----
    def publish(self, listing: dict, **changes) -> dict:
        return self.ok("POST", "/listings", {**listing, "open_to_offers": True, **changes})

    def open_chat(self, listing_id: int) -> int:
        return self.ok("POST", "/conversations", {"listing_id": listing_id})["conversation"]["id"]

    def ask_for(self, chat: int) -> dict:
        """Sends a reservation request and returns it."""
        return self.ok("POST", f"/conversations/{chat}/reservation")["conversation"]["reservations"][-1]

    def reserve(self, chat: int) -> dict:
        """A request, accepted by the seller: the confirmed reservation."""
        view = self.ok("POST", f"/conversations/{chat}/reservation")["conversation"]
        request = view["reservations"][-1]
        self.everyone[view["seller_id"]].ok("POST", f"/reservations/{request['id']}/accept")
        return self.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][-1]

    def notifications(self) -> list[str]:
        return [n["kind"] for n in self.ok("GET", "/me/notifications")["items"]]


def refused(answer, status: int, code: str) -> None:
    assert (answer.status_code, answer.json().get("code")) == (status, code), answer.text


def make_due(engine, table: str, row_id: int, column: str = "expires_at") -> None:
    """Moves a deadline into the past, as if the time had gone by."""
    with engine.begin() as conn:
        conn.execute(text(f"UPDATE {table} SET {column} = '2020-01-01 00:00:00' WHERE id = :id"), {"id": row_id})
