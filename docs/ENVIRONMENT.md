# Configuration

## App

| Define | Default | Use |
|---|---|---|
| `API_BASE_URL` | `http://10.0.2.2:8000` (this computer, seen from the emulator) | Address of the backend. The only one in the app. |
| `ITERRA_DESIGN` | `editorial` | `legacy` starts with the original MVP design. |

No secret belongs in the app. `google-services.json` and `firebase_options.dart` are public client identifiers.

## Server

Every variable is explained in `iterra_backend/.env.example`. The ones to set:

| Variable | Development | Tests | Production (Render) |
|---|---|---|---|
| `DATABASE_URL` | unset: SQLite file `data/iterra.db` | temporary database, created by the tests | Supabase Session pooler, **secret** |
| `ITERRA_REQUIRE_EXTERNAL_DATABASE` | `false` | `false` | `true` |
| `ITERRA_CLOUDINARY_CLOUD_NAME`, `_API_KEY`, `_API_SECRET` | your own, or empty (uploads answer 503) | a local stand-in | **secret** |
| `ITERRA_FIREBASE_SERVICE_ACCOUNT_JSON` | empty: notifications stay inside the app | empty | **secret**, needed for push |
| `ITERRA_EMAIL_PROVIDER`, `ITERRA_EMAIL_FROM` | empty: no e-mail codes | a mailbox inside the tests | `brevo` and the verified sender. Set the provider only once the new APK is given out |
| `ITERRA_BREVO_API_KEY` | empty | empty | **secret** |
| `ITERRA_GOOGLE_CLIENT_IDS` | empty: no Google button | a test value | the OAuth client ID of type Web application (public) |
| `ITERRA_OWNER_EMAIL` | empty: the first moderator | set by the tests | the address of the owner's account, confirmed |
| `ITERRA_MODERATOR_EMAILS` | empty: nobody | set by the tests | optional helpers, separated by commas. They cannot suspend, answer appeals or read the log |
| `ITERRA_RECOMMENDATION_WEIGHTS`, `ITERRA_SIMILARITY_WEIGHTS` | empty: the values in the code | empty | optional, JSON |
| `ITERRA_FEW_LEFT_MAX` | `5`: from 2 to 5 units buyers read "Only a few left" | `5` | optional |
| `ITERRA_BACKGROUND_WORKER` | `true` | `false` | `true` |
| `ITERRA_CORS_ORIGINS` | empty | empty | empty: only a web page would need it |

Secrets go in Render's **Environment** page, or in a local `.env`, which Git ignores.

## Health checks

- `GET /health`: the server runs. Used by Render.
- `GET /health/ready`: the database answers too.
