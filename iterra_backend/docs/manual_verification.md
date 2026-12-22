# Manual verification of the running server (9 Dec 2026)

Run on Linux, Python 3.13, a fresh virtual environment installed from
`requirements-dev.txt`, server started with
`uvicorn app.main:app --host 0.0.0.0 --port 8000`, starting with no database file.
Outputs below are copied from the terminal.

| # | Check | Result |
|---|---|---|
| 1 | Server starts | `Application startup complete.` `/health` → `200 {"status":"ok"}`. `/docs` (Swagger UI) → 200. OpenAPI lists `/listings` (get, post) and `/health`. |
| 2 | `GET /listings` on an empty database | `200 {"items":[],"count":0,"total":0}` |
| 3 | `POST /listings` (coat, 4800 DZD, clothing, very_good, alger, seller `me`, size M) | `201`, body with `"id":1`, `"status":"active"`, `"created_at":"2026-12-09T14:52:48.002367Z"` |
| 4 | `GET /listings` | `200`, the coat, `count` 1, `total` 1 |
| 5 | Row in the SQLite file (`sqlite3`, outside the API) | `(1, 'Wool coat, camel', 4800, 'very_good', 'me', '2026-12-09 14:52:48.002367')` |
| 6 | Stop the server, start it again | |
| 7 | `GET /listings` after the restart | `200`, the same listing with id 1 |
| 8a | `POST` with empty title, price -3, unknown category, condition "broken" | `422`, one `detail` entry per field (`string_too_short`, `greater_than`, `value_error` "unknown category 'x'", `enum`) |
| 8b | `POST` with malformed JSON | `422` `json_invalid` |
| 8c | `GET /listings?limit=500` | `422` `less_than_equal` 100 |
| 8d | `DELETE /listings` | `405 Method Not Allowed` |
| 8e | Listings stored after the invalid requests | still 1 |
| 9 | Database file replaced by random bytes while the server runs | `GET` and `POST` → `503 {"detail":"The database is unavailable. Try again later."}`; the server log has `sqlite3.DatabaseError: file is not a database`; nothing internal is sent to the client |

Also run against this server: the Flutter app's own `ListingApiService`,
`ListingRepository` and `ListingCubit` (`iterra_app/test/live/`), which loaded the feed,
published a listing, saw it at the top of the refreshed feed, got a typed
`invalidRequest` failure for a price of 0, and a `network` failure for a stopped server.
The server log shows `GET 200`, `POST 201`, `GET 200`, `POST 422`.

Automated tests: `pytest` → 31 passed.
