# Iterra backend

The REST API of the Iterra app: accounts, listings, photos, conversations, offers,
reservations, meetings, handovers, reviews and notifications. **FastAPI** and
**SQLAlchemy**, with **SQLite** for local development and **PostgreSQL (Supabase)**
when deployed (`DATABASE_URL`, Alembic migrations). Photos are stored on
**Cloudinary**; push notifications go through **Firebase Cloud Messaging**.

```
router (HTTP) → service (rules, one transaction) → repository (SQL) → database
                                    └→ notification row → background worker → push
```

Design decisions: [`../docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md).

## Project structure

```
iterra_backend/
├── app/
│   ├── main.py            # app, health checks, error handlers, background worker
│   ├── database.py        # engine, one session per request
│   ├── core/              # settings, current user, passwords and tokens, errors, rate limits
│   ├── models/            # tables
│   ├── schemas/           # request and response bodies
│   ├── repositories/      # SQL queries only
│   ├── services/
│   │   ├── user_service.py, account_service.py          # accounts, profiles, data export
│   │   ├── listing_service.py, image_*.py, cleanup_service.py
│   │   ├── conversation_service.py                      # chat
│   │   ├── deal_service.py                              # offers to reviews
│   │   ├── expiry_service.py, worker.py                 # deadlines
│   │   └── notification_service.py, push_*.py           # in-app list and push
│   └── routers/           # auth, users, listings, conversations (and deals), uploads
├── migrations/            # Alembic
├── tests/                 # pytest; app_test_server.py serves the app's end-to-end tests
└── .env.example
```

Why each dependency is there:

| Package | Why |
|---|---|
| `fastapi` | The web framework (routing, validation, Swagger UI). |
| `uvicorn[standard]` | The server that runs the FastAPI app. |
| `SQLAlchemy` | ORM and queries. It keeps SQL out of the routes and lets the database move to PostgreSQL later by changing one URL. |
| `alembic` | Database migrations: builds the PostgreSQL schema on the deployed server (`alembic upgrade head`). |
| `psycopg[binary]` | PostgreSQL driver (psycopg 3), used only when `DATABASE_URL` points to PostgreSQL (Supabase). |
| `pydantic-settings` | Reads `ITERRA_*` settings from the environment or `.env`. |
| `cloudinary` | Official Cloudinary SDK: signed server-side photo uploads. |
| `python-multipart` | Lets FastAPI read the multipart form of `POST /uploads/images`. |
| `pytest`, `httpx2` (dev only) | Run the tests. FastAPI's `TestClient` needs `httpx2`. |

## Endpoints

Everything except `/health`, `/auth/options`, `/auth/register`, `/auth/login`, `/auth/google`, `/auth/password/forgot`, `/auth/password/reset`, `GET /listings…` and `GET /users/…` needs `Authorization: Bearer <token>`, as returned by registering or signing in. Swagger UI is at **http://127.0.0.1:8000/docs** while the server runs.

| Method | Path | What it does |
|---|---|---|
| GET | `/listings` | Search the items for sale, newest first by default |
| POST | `/listings` | Publish a listing |
| GET | `/listings/{listing_id}` | One listing |
| PATCH | `/listings/{listing_id}` | Change my listing |
| DELETE | `/listings/{listing_id}` | Take my listing down (not while units are reserved) |
| GET | `/listings/{listing_id}/stock` | The stock of my listing and its history |
| PUT | `/listings/{listing_id}/stock` | Set the units left: `available`, and `expected`, the figure the seller was looking at |
| POST | `/uploads/images` | Upload product photos |
| POST | `/auth/register` | Create an account and sign in |
| POST | `/auth/login` | Sign in |
| GET | `/auth/options` | Which ways to sign in this server offers |
| POST | `/auth/google` | Sign in, or create an account, with a Google ID token |
| POST | `/auth/email/code` | Send a code to confirm my address |
| POST | `/auth/email/verify` | Confirm my address with the code |
| POST | `/auth/email/correct` | Correct an address that was never confirmed |
| POST | `/auth/password/forgot` | Send a code to choose a new password |
| POST | `/auth/password/reset` | Choose a new password with the code |
| PUT, DELETE | `/me/google` | Link or unlink Google |
| POST | `/auth/logout` | End this session |
| POST | `/auth/password` | Change the password and sign out every other phone |
| GET | `/me` | My account, with the private fields |
| PATCH | `/me` | Change my profile or preferences |
| POST | `/me/delete` | Close my account (needs the password) |
| GET | `/me/listings` | Everything I published, sold items included |
| GET | `/me/reservations` | My requests and reservations as a buyer, newest first |
| GET | `/me/reservation-requests` | What buyers asked me for, newest first |
| GET | `/me/handovers` | My completed sales and purchases, newest first |
| GET | `/me/favourites` | Items I saved, newest first |
| PUT | `/me/favourites/{listing_id}` | Save an item |
| DELETE | `/me/favourites/{listing_id}` | Stop saving an item |
| GET | `/me/blocks` | People I blocked |
| PUT | `/me/blocks/{user_id}` | Block somebody |
| DELETE | `/me/blocks/{user_id}` | Unblock somebody |
| GET | `/me/reports` | Reports I sent |
| POST | `/me/reports` | Report a listing, a person or a handover |
| GET | `/me/notifications` | My notifications, newest first |
| POST | `/me/notifications/read` | Mark some or all as read |
| PUT | `/me/devices` | Receive push notifications on this phone |
| GET | `/users/{user_id}` | A public profile |
| GET | `/users/{user_id}/listings` | What somebody sells and sold |
| GET | `/users/{user_id}/reviews` | Verified reviews about somebody |
| GET | `/conversations` | My conversations, latest first |
| POST | `/conversations` | Open my conversation about an item |
| GET | `/conversations/{conversation_id}` | A conversation and its messages |
| POST | `/conversations/{conversation_id}/messages` | Send a text or a photo |
| POST | `/conversations/{conversation_id}/read` | Mark messages as read |
| POST | `/conversations/{conversation_id}/offers` | Make an offer |
| POST | `/offers/{offer_id}/counter` | Answer with another amount |
| POST | `/offers/{offer_id}/accept` | Accept an offer or counteroffer |
| POST | `/offers/{offer_id}/decline` | Decline an offer or counteroffer |
| POST | `/offers/{offer_id}/withdraw` | Withdraw my offer |
| PATCH | `/conversations/{conversation_id}/state` | Pin or star it, for me |
| DELETE | `/conversations/{conversation_id}` | Delete it, for me |
| PATCH | `/messages/{message_id}` | Edit my message |
| DELETE | `/messages/{message_id}?for=me\|everyone` | Delete a message for me, or mine for everyone |
| POST | `/conversations/{conversation_id}/reservation` | Ask to reserve the item (buyer); optional body `{"quantity": 2}` |
| POST | `/reservations/{reservation_id}/accept` | Accept a request (seller): its units are held for 24 h |
| POST | `/reservations/{reservation_id}/reject` | Decline a request (seller) |
| POST | `/reservations/{reservation_id}/cancel` | Cancel a reservation |
| POST | `/reservations/{reservation_id}/meetings` | Suggest where and when to meet |
| POST | `/meetings/{meeting_id}/agree` | Agree to a meeting |
| POST | `/meetings/{meeting_id}/decline` | Decline a meeting |
| POST | `/reservations/{reservation_id}/handover-code` | Get a one-time code to show |
| POST | `/reservations/{reservation_id}/handover-confirm` | Confirm the handover with the other person's code |
| POST | `/handovers/{handover_id}/review` | Review the other person |
| GET | `/listings/{listing_id}/similar` | Items comparable to this one, closest first; `same_size` for the exact size only |
| GET | `/me/recommendations` | Picked for me, page by page, with a reason code for each item |
| POST | `/me/activity` | What I saw, opened and searched, for my recommendations only |
| PUT, DELETE | `/me/recommendations/feedback/{listing_id}` | Not interested, more or less like this; take it back |
| DELETE | `/me/recommendations/history` | Forget what I saw, searched and answered |
| GET | `/me/drafts` | My unfinished listings |
| PUT, DELETE | `/me/drafts/{draft_id}` | Save a draft (anything may be missing); delete it |
| GET | `/me/moderation` | Decisions about me, with their reason and my appeals |
| POST | `/me/moderation/{action_id}/appeal` | Contest a decision (once, within 14 days) |
| POST | `/auth/appeal` | The same for somebody who cannot sign in, with their password or Google |
| GET | `/admin/overview` | Moderators: the figures of the desk |
| GET | `/admin/reports` | Moderators: reports by status, target, reason and words |
| GET | `/admin/reports/{report_id}` | Moderators: one report, the account and the listing |
| POST | `/admin/reports/{report_id}/decision` | Moderators: dismiss, warn, restrict, suspend, disable, remove the listing… |
| GET | `/admin/appeals`, `/admin/appeals/{appeal_id}` | Owner: appeals and the decisions they are about |
| POST | `/admin/appeals/{appeal_id}/decision` | Owner: under review, accept (takes the decision back) or reject |
| GET | `/admin/actions` | Owner: the log of every decision |
| GET | `/health` | Liveness check |
| GET | `/health/ready` | Readiness check: the database answers |

Errors: `{"detail": "...", "code": "..."}` for business rules (`409` the state changed, `403` not allowed, `404` not found or not yours), `422` with FastAPI's list for an invalid body, `429` too many requests, `503` database or Cloudinary unavailable. Repeating a request that already succeeded (accepting twice, the same message `client_id`, the same `Idempotency-Key`) returns the first result.

### Publishing a listing (`POST /listings`)

```json
{
  "title": "Wool coat, camel",
  "description": "Worn two winters.",
  "price": 4800,
  "category_id": "clothing",
  "condition": "very_good",
  "wilaya_id": "alger",
  "open_to_offers": true,
  "photo_count": 3,
  "image_refs": [],
  "attributes": [
    {"label": {"en": "Size", "fr": "Taille", "ar": "المقاس"},
     "value": {"en": "M", "fr": "M", "ar": "M"}}
  ]
}
```

Validation rules:
- `title`: 1 to 80 characters, trimmed.
- `price`: whole DZD, more than 0.
- `category_id` and `wilaya_id`: must be ids the app knows (`app/core/reference.py`).
- `condition`: one of `new_with_tags`, `like_new`, `very_good`, `good`, `fair`.
- `photo_count`: 1 to 8.
- `image_refs`: optional, at most 8 different `https://` URLs; when given, their number must equal `photo_count`. When Cloudinary is configured they must be images of that account (`https://res.cloudinary.com/<cloud name>/image/upload/…`), as returned by `POST /uploads/images`.
- The seller is the signed-in user. A `seller_id` sent by an old app is ignored.
- Unknown fields are refused. The client cannot set `id`, `status` or `created_at`.

The server adds `id` (an integer it assigns), `status` (`active`) and `created_at` (UTC, ISO 8601, for example `2026-12-09T14:52:48.002367Z`).

## Database schema

| Table | Holds | Notable constraints |
|---|---|---|
| `users`, `auth_sessions` | Accounts; hashed passwords and session tokens | Unique e-mail and username |
| `listings`, `publish_keys` | Items; idempotency keys | `owner_id` is empty for items published before accounts |
| `uploads` | Who uploaded which photo, and whether it is used | |
| `conversations`, `messages` | One conversation per buyer and item | Unique `client_id` per sender |
| `offers`, `reservations`, `meetings`, `handovers` | The deal | At most one confirmed reservation and one open request per conversation, one handover per reservation; `reservations.quantity` units, `price` is for all of them |
| `stock_movements` | What happened to the stock of each listing | Written with the change it describes, never edited |
| `reviews` | Ratings after a handover | One per person and handover |
| `notifications`, `device_tokens` | In-app list and push queue; phones | |
| `favourites`, `blocks` | | Unique pairs |
| `listing_variants` | The sizes and colors of a listing, each with its own units | Unique size and color per listing; `reservations.variant_id` says which one |
| `listing_drafts` | Unfinished listings, private to their author | |
| `listing_interests`, `searches`, `recommendation_feedback`, `recommendation_profiles`, `recommendation_links` | What the recommendations learn from, the calculated page of each person, items liked by the same people | Erased with the account, or on request |
| `reports`, `moderation_actions` | Reports with a copy of what was reported; every decision, its author, reason, note, previous and new status | On PostgreSQL a trigger refuses to change or delete a decision |
| `appeals` | Who contests which decision, why, and the answer | One per decision |
| `email_codes` | Salted hashes of the codes sent by e-mail | One use, 15 minutes, 5 attempts |
| `conversation_states`, `hidden_messages` | What each person pinned, starred, deleted for themselves | One per person |

Exact columns: `app/models/` and the migrations. A test checks that both agree.

### Migrations (Alembic)

`20261212_0001` creates the Sprint 1 tables; `20261221_0002` adds accounts and deals without changing existing rows; `20261224_0003` adds reservation requests, message changes, the organised inbox, moderation, e-mail codes and Google, also without changing or removing existing data (accounts that exist are not forced to confirm their address, reservations that are held stay held). `20261224_0005` adds sizes and colors, drafts, recommendations and appeals; existing listings keep their single quantity. They run with

```bash
alembic upgrade head
```

from `iterra_backend/`, against the database the server would use (`DATABASE_URL`, else `ITERRA_DATABASE_URL`, else the local SQLite file). On the deployed server it runs on every start, just before uvicorn (see `../render.yaml`); once the database is up to date it changes nothing. It never drops a table: a table that already exists (for example in a `data/iterra.db` created by Sprint 1) is kept with its data, and `alembic downgrade` below the first revision is refused. Locally with SQLite you do not need to run it: the server still creates missing tables on start-up as before.

A later schema change gets a new revision (`alembic revision -m "..."`, then write `upgrade()`), never an edit of the first one.

Deployment (Supabase PostgreSQL + Render): see [`../DEPLOYMENT_GUIDE.md`](../DEPLOYMENT_GUIDE.md).

## Stock

`listings.quantity` counts every unit offered so far. Nothing else is stored:
reserved units are the sum of the active reservations, sold units the sum of the
completed ones, and `available = quantity - reserved - sold`. Every change locks the
listing row first, so two requests at the same moment are handled one after the other.
`StockService.settle` is the only place that decides the status: `active` while units
are left, `reserved` when the rest is only held, `sold` (sold out) when nothing is left
or held. New stock makes a sold-out listing `active` again. `removed` is separate.
Pending requests hold nothing; units are committed when the seller accepts.

`20261224_0004` adds this: every existing listing becomes one unit and keeps its status.

## Items published before accounts

They stay in the feed without an owner: they can be viewed, not contacted, edited or reserved.

## Product photos (Cloudinary)

The app sends each photo to `POST /uploads/images`; this server uploads it to Cloudinary with the official Python SDK (`cloudinary`), signed with the API secret on the server, and returns the secure HTTPS URL. The app then publishes the listing with those URLs in `image_refs`. The API key and secret are read only from the environment or `.env` (never committed, never logged, never returned; the secret is a `SecretStr`). Without them the endpoint answers `503` and everything else works.

Setup:
1. Create a free account at https://cloudinary.com/users/register_free and open the Console.
2. Go to **Settings → API Keys** (gear icon at the bottom left). The **Cloud name** is at the top of that page. Use the existing key or **Generate New API Key**; copy the **API Key** and reveal and copy the **API Secret**.
3. In `iterra_backend/.env` (copy of `.env.example`) set `ITERRA_CLOUDINARY_CLOUD_NAME`, `ITERRA_CLOUDINARY_API_KEY`, `ITERRA_CLOUDINARY_API_SECRET`. Restart the server.
4. Photos go to the folder `ITERRA_CLOUDINARY_FOLDER` (`iterra/listings`), named by the app's photo id (`ph_…`), so a retried upload returns the same image instead of a copy.

Limits (all in `.env`): `ITERRA_UPLOAD_MAX_IMAGE_BYTES` (5 MB), `ITERRA_UPLOAD_MAX_FILES` (8), `ITERRA_UPLOAD_RATE_LIMIT` images per `ITERRA_UPLOAD_RATE_WINDOW_SECONDS` per client IP (60 per 10 minutes).

## Run it locally

Requires Python 3.10 or newer.

macOS / Linux:

```bash
cd iterra_backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env            # optional, the defaults work
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Windows (PowerShell):

```powershell
cd iterra_backend
py -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
copy .env.example .env          # optional
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

`--host 0.0.0.0` makes the server reachable from the Android emulator and from a phone on the same Wi-Fi. Use `--host 127.0.0.1` if only this computer should reach it.

Then open http://127.0.0.1:8000/docs and try **GET /listings** with "Try it out"; use **Authorize** with a token for the rest.

### Quick check with curl

```bash
curl http://127.0.0.1:8000/listings
curl -X POST http://127.0.0.1:8000/auth/login -H "content-type: application/json" \
  -d '{"email":"test@example.com","password":"<a test password>"}'
```

### Tests

```bash
pytest
```

Each test stores its data in its own temporary SQLite file. Starting the test
client runs the app's start-up, which may create an empty `data/iterra.db`
(ignored by Git); no test data is written to it.
`test_accounts.py`, `test_deals.py`, `test_concurrency.py` (simultaneous requests)
and `test_background.py` (expiry, push queue, photo clean-up) cover accounts and
deals; the others cover listings, uploads and database failures.

`tests/test_database_config.py` covers the database settings (SQLite default,
`DATABASE_URL`, Supabase URL forms, TLS, pooling, no password in logs, Arabic
stored as UTF-8). `tests/test_migrations.py` runs the Alembic migration on
SQLite and checks it matches the models. Its PostgreSQL tests run only
against a throw-away local server you name (never Supabase):

```bash
ITERRA_TEST_POSTGRES_URL=postgresql://postgres@127.0.0.1:5432/postgres pytest
```

Each run works in a new schema that is dropped afterwards.

## Connect the Flutter app

See "Backend connection" in `iterra_app/README.md`. In short:

| Where the app runs | Command |
|---|---|
| Android emulator (same computer) | `flutter run` (default `http://10.0.2.2:8000`) |
| Phone on the same Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://<computer-LAN-IP>:8000` |
| Deployed backend (Render) | `.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://iterra-sprint1.onrender.com -Mode debug` (from `iterra_app/`) |
