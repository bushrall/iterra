# Iterra: free cloud deployment guide ($0)

This guide describes how the Iterra Sprint 1 backend is deployed on free plans. The Sprint 1 instance runs at **https://iterra-sprint1.onrender.com** (Render web service, Supabase PostgreSQL, Cloudinary). Follow the same steps to deploy your own copy. What was verified is listed in [section 12](#12-what-was-tested-and-what-was-not).

Target architecture, all on free plans:

```
Flutter app (APK)
   │  HTTPS
   ▼
FastAPI on Render (free web service)  ──►  Cloudinary (existing account, free plan)
   │  PostgreSQL over TLS (Supabase Session pooler, port 5432)
   ▼
Supabase PostgreSQL (free project)

Firebase Cloud Messaging: unchanged (existing Firebase project, app side only)
```

The app only knows the public HTTPS address of the backend. The database password and the Cloudinary secret exist only in Render's environment settings (and in your local `iterra_backend/.env`). They are never in the app, the Git repository, the ZIP or this guide.

---

## 1. Run the backend locally with SQLite (unchanged)

```powershell
cd <project root>\iterra_backend
python -m pip install -r requirements-dev.txt
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8001
```

- With no `DATABASE_URL`, the server uses `iterra_backend/data/iterra.db` and creates missing tables on start-up, as before. The path is now resolved from `iterra_backend/`, so it is the same file whatever folder you start from.
- Check: <http://127.0.0.1:8001/health> answers `{"status":"ok"}`.
- Emulator APK for this server: `--dart-define=API_BASE_URL=http://10.0.2.2:8001` (unchanged).
- Tests: `python -m pytest` (from `iterra_backend/`).

Make sure `DATABASE_URL` is **not** set in your Windows environment while developing locally, or the server will use that database instead of SQLite.

## 2. Create a free Supabase project

1. Sign in at <https://supabase.com/dashboard> (free account, no card needed).
2. **New project**. Organization plan: **Free**. Do not enable any add-on: no IPv4 add-on, no compute upgrade, no PITR.
3. Name: `iterra`. Region: **Central EU (Frankfurt)**, the same region as the Render service below, to keep each query fast.
4. Set a **database password**. Prefer letters and digits only (for example 24 random alphanumeric characters), so it needs no escaping in a URL. Store it in your password manager. Never paste it into a chat, a document or the code.
5. Wait until the project is ready. You do **not** need to create tables: the backend's migration creates them on its first start.

## 3. Get the right connection string

In the project dashboard, click **Connect** (top bar) and then the **Connection string** tab. Choose:

- **Type:** URI
- **Method:** **Session pooler**

It looks like this (placeholders):

```
postgresql://postgres.<project-ref>:[YOUR-PASSWORD]@aws-0-eu-central-1.pooler.supabase.com:5432/postgres
```

Copy it exactly as shown, then replace `[YOUR-PASSWORD]` (brackets included) with your database password. The pooler host may begin with `aws-1-` instead of `aws-0-`: keep what the dashboard shows. If the password contains special characters such as `@ : / ? # %`, percent-encode them (for example `@` → `%40`).

## 4. Which connection method, and why

| Method | Port | Works from Render free? | Use for Iterra? |
|---|---|---|---|
| Direct connection (`db.<ref>.supabase.co`) | 5432 | No. It is IPv6 only on the free plan, and IPv4 is a paid add-on | No |
| **Session pooler** (`…pooler.supabase.com`) | **5432** | **Yes (IPv4)** | **Yes** |
| Transaction pooler (`…pooler.supabase.com`) | 6543 | Yes (IPv4) | Works too, as a fallback |

The backend is one long-running server process with a small, reused connection pool. That is exactly the case the Session pooler is for. The backend is also safe on the Transaction pooler, because it never uses prepared statements (`prepare_threshold=None`). If you ever see "max clients reached" errors on the Session pooler, switch the port to 6543 and nothing else.

What the backend does with the URL (`app/database.py`):

- `postgres://` and `postgresql://` are both accepted and use the psycopg 3 driver.
- TLS is required (`sslmode=require` is added for any non-local host).
- The pool is small: 3 connections plus 2 extra (`ITERRA_DATABASE_POOL_SIZE`, `ITERRA_DATABASE_MAX_OVERFLOW`). Each connection is checked before use (`pool_pre_ping`), because free tiers close idle connections, and recycled after 5 minutes. Connecting gives up after 10 seconds.
- Each request opens one session and always closes it.
- The URL and password are never logged. The start-up log shows only `Database: postgresql on <host>:5432/postgres`.

## 5. The database environment variable

| Where | Variable | Value |
|---|---|---|
| Render (production) | `DATABASE_URL` | The Session-pooler URI from step 3, password filled in |
| Local `.env` (optional) | `DATABASE_URL` | Only if you want your local server to use Supabase. Normally leave it unset |

Which value is used (checked by `tests/test_database_config.py`):

1. A variable in the **process environment** (Render's Environment page, or `$env:...` in PowerShell) beats the same setting in the `iterra_backend/.env` file.
2. Within the same place, `DATABASE_URL` beats `ITERRA_DATABASE_URL`.
3. With neither set anywhere, the server uses the SQLite file `iterra_backend/data/iterra.db`.

For example: `ITERRA_DATABASE_URL` set in PowerShell beats a `DATABASE_URL` written in `.env`. On Render there is no `.env` file (it is not in Git), so only the Environment page counts.

**Optional: migrate Supabase from your computer before the first deploy.** This needs the Session-pooler URI and sends nothing anywhere else:

```powershell
cd <project root>\iterra_backend
$env:DATABASE_URL = Read-Host "Supabase session pooler URI"   # pasted in this window only, not saved to disk
python -m alembic upgrade head
python -m alembic current           # shows 0002_accounts_and_deals (head)
Remove-Item Env:DATABASE_URL
```

This step is not required: Render runs the same command on every start.

### What the migrations do

The second one, `20261221_0002_accounts_and_deals.py`, is described in section 14.

`migrations/versions/20261212_0001_initial_schema.py` creates the two existing tables, `listings` and `publish_keys`, with the same columns, indexes, check constraints and foreign key as the SQLAlchemy models. A test compares them automatically. On PostgreSQL it also turns on **Row Level Security** for these tables. Supabase's automatic REST API, which uses the `anon` and `authenticated` roles, then sees no rows. The backend connects as the table owner, which RLS does not restrict, so the backend keeps working.

It is safe to run on every deploy: tables that exist are kept, a second run changes nothing, and downgrading below it is refused. Nothing is ever dropped.

## 6. Deploy the backend on Render (free)

Render deploys from a Git repository.

### 6a. Put the code on GitHub (free, private repository recommended)

1. Create an empty **private** repository on GitHub, for example `iterra`.
2. In `<project root>` (run `git init` first if it is not a repository yet), before the first commit, check that `git status` does **not** list:
   - `iterra_backend/.env`
   - `*.apk` or `*.zip` files
   - `backups_*` folders
   - `iterra_backend/data/iterra.db`

   The new root `.gitignore` and `iterra_backend/.gitignore` exclude them.
3. Commit and push. `render.yaml` must be at the repository root, next to `iterra_backend/` and `iterra_app/`.

### 6b. Create the service

**Option A: Blueprint** (uses `render.yaml`)

1. In the Render dashboard, go to **New → Blueprint** and connect the GitHub repository.
2. Render shows one service, `iterra-api`, on the **Free** plan. It asks for the secret values (`sync: false`):
   - `DATABASE_URL`
   - `ITERRA_CLOUDINARY_CLOUD_NAME`
   - `ITERRA_CLOUDINARY_API_KEY`
   - `ITERRA_CLOUDINARY_API_SECRET`
   - `ITERRA_FIREBASE_SERVICE_ACCOUNT_JSON` (may stay empty)

   Paste them there and nowhere else.
3. **Apply**.

**Option B: by hand** (New → Web Service, same values)

| Setting | Value |
|---|---|
| Language / Runtime | Python 3 |
| Branch | `main` |
| Region | Frankfurt |
| **Root Directory** | `iterra_backend` |
| **Build Command** | `pip install -r requirements.txt` |
| **Start Command** | `alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port $PORT --proxy-headers --forwarded-allow-ips='*'` |
| **Instance type** | **Free** |
| Health Check Path | `/health` |
| Auto-Deploy | Off (optional) |

Do **not** add a disk: disks are paid, and the database lives in Supabase.

### 6c. Environment variables on Render

| Name | Value | Secret? |
|---|---|---|
| `PYTHON_VERSION` | `3.14.6`: the version the tests ran on. Render accepts any released, fully qualified version from 3.7.3 onward; its default for new services is 3.14.10. All requirements have prebuilt Linux wheels for Python 3.14, which was checked with `pip download --platform manylinux…`. | no |
| `DATABASE_URL` | Supabase Session-pooler URI | **yes** |
| `ITERRA_REQUIRE_EXTERNAL_DATABASE` | `true`. The server refuses to start on SQLite, so a missing `DATABASE_URL` cannot silently store listings on a disk that is wiped at each restart | no |
| `ITERRA_CLOUDINARY_CLOUD_NAME` | your cloud name | yes |
| `ITERRA_CLOUDINARY_API_KEY` | your API key | **yes** |
| `ITERRA_CLOUDINARY_API_SECRET` | your API secret | **yes** |
| `ITERRA_CLOUDINARY_FOLDER` | `iterra/listings` | no |
| `ITERRA_FIREBASE_SERVICE_ACCOUNT_JSON` | the whole JSON of the Firebase service-account key; leave empty to run without push | **yes** |

The optional variables keep their defaults: `ITERRA_UPLOAD_*`, `ITERRA_DATABASE_POOL_SIZE`, `ITERRA_DATABASE_MAX_OVERFLOW`, `ITERRA_DATABASE_POOL_RECYCLE_SECONDS`, `ITERRA_CLOUDINARY_TIMEOUT_SECONDS` and `ITERRA_DATABASE_ECHO` (keep `false`). See `iterra_backend/.env.example`. Render injects `PORT` itself: do not set it.

### 6d. What a good first deploy log looks like

```
Running upgrade  -> 0001_initial_schema, Initial schema ...   (first deploy only)
INFO:     Database: postgresql on aws-0-eu-central-1.pooler.supabase.com:5432/postgres
INFO:     Uvicorn running on http://0.0.0.0:10000
```

Common start-up failures. None of these messages contain the password.

- `DATABASE_URL is not a valid database URL`: a typo in the URI, or an unescaped special character in the password.
- `password authentication failed`: wrong password, or the user is not `postgres.<project-ref>` (copy it from step 3).
- `connection ... timeout` or `Network is unreachable`: you used the direct host. Use the Session pooler.
- `ITERRA_REQUIRE_EXTERNAL_DATABASE is true but no PostgreSQL DATABASE_URL is set`: `DATABASE_URL` is missing.

## 7. Cloudinary environment variables

The three Cloudinary values come from the Cloudinary Console (**Settings → API Keys**). Set them only in Render's **Environment** page (and in your own local `.env`). They are read on the server only; the app never sees them. The upload contract (`POST /uploads/images`) and its protections are unchanged:

- file type checked from the content
- size and count limits
- per-IP rate limit
- `photo_ids` so a retry never stores a second copy
- strict checking of Cloudinary's answers
- error messages free of secrets

## 8. Verify `/health` and the API

Replace the address with your service's address (shown at the top of the Render service page):

```powershell
$api = "https://YOUR-RENDER-SERVICE.onrender.com"
curl.exe -s "$api/health"                 # {"status":"ok"}
curl.exe -s "$api/health/ready"           # the database answers too
curl.exe -s "$api/listings?limit=1"       # {"items":[...],"count":...,"total":...}
```

The first call after a quiet period can take up to about a minute (see the free-tier limits below). `$api/docs` shows the Swagger UI. A `503 {"detail":"The database is unavailable..."}` on `/listings` while `/health` is OK means the server is up but cannot reach Supabase. Check `DATABASE_URL`, and check whether the Supabase project is paused.

## 9. Build the Flutter app with the deployed HTTPS URL

Only after step 8 works. The script is `iterra_app\scripts\build_deployed_apk.ps1`. It replaces `build_release_apk.ps1`, whose name was misleading because it built a debug APK by default. `-Mode` is now **required**, so the kind of APK is always chosen on purpose:

```powershell
cd <project root>\iterra_app
.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://YOUR-RENDER-SERVICE.onrender.com -Mode debug -DryRun   # checks only, builds nothing
.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://YOUR-RENDER-SERVICE.onrender.com -Mode debug          # recommended
```

| `-Mode` | Flutter command it runs | APK produced | Size (Sprint 1) | Signing |
|---|---|---|---|---|
| `debug` (recommended, same kind as the Sprint 1 demo APK) | `flutter build apk --debug --dart-define=API_BASE_URL=<url>` | `build\app\outputs\flutter-apk\app-debug.apk`, copied to `build\deployed\Iterra_debug_<host>.apk` | about 240 MB | Android debug key |
| `release` | `flutter build apk --release --dart-define=API_BASE_URL=<url>` | `app-release.apk`, copied to `build\deployed\Iterra_release_<host>.apk` | about 60 MB | **also the Android debug key** |
| `release -SkipLint` | `android\gradlew.bat assembleRelease -x lintVital… -Pdart-defines=<base64 of API_BASE_URL=url>` (when release lint fails because it needs JDK 21) | same as `release` | about 60 MB | Android debug key |

`-Mode release` really uses Android's release build type (optimised, no debugging). But the project has no production keystore: `android/app/build.gradle.kts` signs release builds with the debug key. **Neither mode produces a production-signed or Play-Store-ready APK.** That is fine for installing on a phone for the professor; it is not a store release.

What the script checks before building:

- **Address.** It must be `https://` and a public host name. It refuses:
  - `localhost`, `127.x`, `::1` and `*.localhost`
  - the emulator hosts `10.0.2.2` and `10.0.3.2`
  - private LAN ranges: `10.x`, `172.16–31.x`, `192.168.x`, `169.254.x`, IPv6 `fc`/`fd`/`fe80`, and `*.local`
  - host names without a dot
  - the placeholders `YOUR-RENDER-SERVICE`, `your-domain` and `example.com`
  - a user name or password in the URL
  - any path, query or fragment
- **Flutter.** The `-Flutter` executable (default `C:\src\flutter\bin\flutter.bat`) must report **Flutter 3.50.x and Dart 3.14.x**. The old global Flutter 3.47.8 is refused. With `-SkipLint`, `android\local.properties` must point Gradle to that same SDK.
- **Result.** After the build, the APK must be newer than the start of the build. A stale APK from an earlier build is never reported as the result.

The same single `API_BASE_URL` value is used by every backend call (listings and photo uploads). No other place in the app holds a server address.

## 10. Test the APK without your computer

1. Turn your computer off, or at least stop the local uvicorn, so nothing can be served from it.
2. Install the APK on a real phone (copy the file, allow "install unknown apps").
3. Turn **Wi-Fi off** and use mobile data. This proves the app talks to Render and not to a LAN address.
4. Open `https://YOUR-RENDER-SERVICE.onrender.com/health` once in the phone's browser and wait for `{"status":"ok"}`. This wakes the server.
5. In the app:
   - The Home feed "Just listed" loads from the server.
   - Publish a listing with 1 or 2 photos. Use your own harmless test photos: they go to your real Cloudinary account.
   - Pull to refresh: the listing is there.
   - Restart the app: it is still there. That shows it is stored in Supabase, not on the phone.
6. On a second device, or with the app reinstalled, the same listing is visible.
7. Then follow the two-phone checklist in `docs/TESTING.md`.

## 11. Free-tier limits to know (and to tell the professor)

**Render (free web service)**

- **Sleeps after 15 minutes without requests.** The next request wakes it, which takes up to about a minute. See *Cold start: what the app does* below.
- 750 free instance hours per workspace per month. One service running all month fits; spun-down time is not counted. If the hours run out, free services are suspended until the next month.
- Render may restart a free service at any time, and the local disk is wiped then. That is why the database is in Supabase and `ITERRA_REQUIRE_EXTERNAL_DATABASE=true` is set.
- Monthly outbound bandwidth and build minutes are limited. A demo stays far below them.

### Cold start: what the app does

Render holds the first request while the service wakes up (about a minute, according to Render), then answers it. The app now handles this as follows (`lib/data/remote/transient_retry.dart`; tested with simulated timeouts in `test/unit/transient_retry_test.dart`):

| Call | Before this review | Now |
|---|---|---|
| `GET /listings` (Home "Just listed", refresh) | One attempt, 10 s. A sleeping server always failed the first time. | Up to 3 attempts that wait 10 s, then 20 s, then 30 s, with pauses of 1 s and 2 s between them: **at most about 63 s**. Retried only after a timeout, a lost connection or HTTP 502/503/504. The usual loading state shows meanwhile; after the last attempt the usual error with its retry button appears. With no network at all, the error appears after about 3 s. |
| `POST /listings` with an Idempotency-Key (every publication with real photos) | One attempt, 10 s | Same retry. Every attempt sends the **same key and body**, so the server returns the listing stored by an earlier attempt instead of a duplicate. The key is kept on the draft until the server confirms. |
| `POST /uploads/images` | One attempt, 90 s timeout | Unchanged: not retried automatically. 90 s covers a wake-up of about a minute plus a compressed photo. If it still fails, the existing "retry" in the sell flow skips photos already uploaded and re-sends the others with the same photo ids, so Cloudinary never stores a second copy. |

HTTP 4xx answers (validation, the 429 rate limit), HTTP 500 and malformed answers are never retried. No UI was changed.

Limits that remain:

- If waking up takes longer than about 63 s, the first load still shows the error. Tap retry (the server is awake by then).
- The very first photo upload after a long sleep has 90 s in total for the wake-up and the upload. On a slow 3G connection that may not be enough, and the user then taps retry.
- These timings come from simulated tests, not from a real Render cold start (not tested).

**Before a demo:** open `https://YOUR-RENDER-SERVICE.onrender.com/health` in a browser and wait for `{"status":"ok"}`. The app then answers immediately.

**Supabase (free project)**

- **Paused after about 1 week with too little database activity.** A paused project makes `/listings` answer 503. Restore it from the Supabase dashboard (**Restore project**, free), which takes a few minutes. Open the app or call `/listings` at least every few days around the submission dates.
- 500 MB database size per project. Iterra's listings are a few KB each.
- 2 active free projects per organization.

**Cloudinary (free plan):** the monthly credit limits of your existing account apply. Uploads are capped by the server's size, count and rate limits.

**Firebase Cloud Messaging:** free, unchanged.

## 12. What was tested, and what was not

On 12 December 2026 the Sprint 1 version was checked on the deployed server and on the Android emulator. The version described in section 14 has **not** been deployed. Its test results and what they do not cover are in `docs/TESTING.md`.

## 13. Security notes and limitations

- Publishing, uploading, chat and deals need an account. Uploads are limited to JPEG, PNG or WebP (checked from the content), 5 MB per image, 8 per request and 60 images per 10 minutes per address.
- Limits are counted in memory: they start again when Render restarts the service.
- Listings only accept image URLs from your own Cloudinary account, when Cloudinary is configured.
- Secrets live only in Render's environment and your local `.env`. `.env` is ignored by Git and is not in the source ZIP.
- The Firebase client files (`google-services.json`, `firebase_options.dart`) are client configuration, meant to ship inside the app. They are not server secrets.
- Supabase's automatic REST API cannot read or write the Iterra tables (RLS on, no policies). You may also switch the Data API off in Supabase (**Project Settings → Data API**), since Iterra does not use it.

## 14. Updating the Sprint 1 server to this version

Nothing here has been done yet. Read the consequences first.

**What changes**

- Migration `0002_accounts_and_deals` runs at the first start. It only adds: new tables, and one empty column, `owner_id`, on `listings`. No row is changed or deleted, and it applies completely or not at all.
- Existing listings stay visible without an owner. Nobody can contact their seller or edit them. To hide them, change their `status` later; do not delete them.
- The Sprint 1 APK can still browse, but it can no longer publish or upload, because both now need an account. Everyone needs the new APK.
- Going back: redeploy the previous commit in Render. The new tables do no harm to the old code, so leave them. The old start command must not run `alembic upgrade head` on a database it does not know: set its start command to `uvicorn app.main:app --host 0.0.0.0 --port $PORT` for that time.

**Steps**

1. In Supabase, make a backup. The free plan has no automatic one: use `pg_dump` with the Session-pooler address, from your computer.
2. Push this version to the repository that Render reads.
3. In Render, **Environment**: add `ITERRA_FIREBASE_SERVICE_ACCOUNT_JSON` if you want push. Firebase Console, **Project settings → Service accounts → Generate new private key**. Paste the JSON only in Render.
4. In Render, **Settings → Start Command**: use the one in section 6b.
5. **Manual Deploy → Deploy latest commit.** The log must show `Running upgrade 0001_initial_schema -> 0002_accounts_and_deals`.
6. Open `/health/ready`, then `/listings?limit=1`.
7. Install the new APK and follow the checklist in `docs/TESTING.md`.

## 15. Updating the deployed server to the refinement version (24 December 2026)

Follow this order.

1. **Back up Supabase** (`pg_dump` with the Session pooler address).
2. **Replace** `iterra_backend/` in the repository Render reads, and `render.yaml` at its root with the one supplied. The build and start commands do not change. Do not commit any `.env`.
3. In Render, choose **Manual Deploy**. The start command runs `alembic upgrade head`, which applies the migration.
4. Check `/health` and `/health/ready`, then sign in with an existing account.
5. **Build and give out the new APK** (below).
6. Add the optional services below in Render's **Environment** page. `ITERRA_EMAIL_PROVIDER` comes **last**, once people have the new APK, because the old one has no page to type a code in.

Going back: redeploy the previous commit with the start command `uvicorn app.main:app --host 0.0.0.0 --port $PORT --proxy-headers --forwarded-allow-ips='*'`, without `alembic upgrade head`, because the old code does not know the new migration. The new columns and tables do it no harm.

### E-mail codes (Brevo)

Render's free plan blocks the usual e-mail ports, so the backend uses Brevo's HTTPS service, which has a free plan of 300 e-mails a day.

1. Create a Brevo account, verify a sender address, and create an API key.
2. Set `ITERRA_BREVO_API_KEY` and `ITERRA_EMAIL_FROM` (the verified address).
3. Set `ITERRA_EMAIL_PROVIDER` to `brevo`.

Without it, new accounts are not asked for a code and "Forgot password" is not offered.

### Google sign-in

1. On the computer that builds the APK, get the SHA-1 of its debug key:
   `keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android`
2. In the Firebase console, under Project settings, Android app `dz.iterra.iterra`, add this SHA-1.
3. Under Authentication, Sign-in method, enable Google. Copy the **Web client ID** it shows.
4. Set `ITERRA_GOOGLE_CLIENT_IDS` to that Web client ID.

The app gets this ID from the server, so it does not need to be built again. The button appears only once this is set. An APK built on another computer has another SHA-1, which must be added too.

### Moderators

Set `ITERRA_MODERATOR_EMAILS` to the addresses, separated by commas. Each one needs an Iterra account with a confirmed address, so e-mail codes or Google must be on.

### Push notifications

`ITERRA_FIREBASE_SERVICE_ACCOUNT_JSON`, as in the existing deployment guide. If it is already set, there is nothing to do.

### Optional settings

| Variable | Default |
|---|---|
| `ITERRA_MESSAGE_EDIT_MINUTES` | 60 |
| `ITERRA_MESSAGE_DELETE_MINUTES` | 1440 (24 hours) |
| `ITERRA_REQUIRE_VERIFIED_EMAIL` | true: new accounts confirm before they publish, write or reserve |
| `ITERRA_EMAIL_FROM_NAME` | Iterra |

### Building the APK

A new APK is needed. In PowerShell, on the usual computer:

```powershell
cd iterra\iterra_app
C:\src\flutter\bin\flutter.bat pub get
.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://YOUR-RENDER-SERVICE.onrender.com -Mode release
```

- The result is in `build\deployed\`. Use `-Mode debug` for the same kind of APK as before.
- If the release build stops on lint because of the Java version, add `-SkipLint`.
- Built on the same computer as the current APK, it installs over it and keeps the session. Built on another one, the old app must be uninstalled first.
- `google-services.json` does not change.

## 16. Updating the deployed server to the quantity version (24 December 2026)

No new service, no new secret. In this order:

1. Back up the Supabase database (Database, Backups, or `pg_dump`).
2. Deploy the backend. Migration `0004_stock` runs by itself at the start, as before (`alembic upgrade head`). If the server is still on an older version, the missing migrations run first, in order.
3. Open `/health`, then a listing you know: `quantity` is 1 and its status is unchanged.
4. Build and give out the new APK (same command as in section 15). `google-services.json` does not change.

The APK already installed keeps working with the new server: it publishes and reserves one unit at a time. The new APK also works with the old server, without quantities. Deploy the server first all the same, because an old server refuses a listing with several units.

The migration cannot be undone by `alembic downgrade`: go back with the backup.

Optional setting: `ITERRA_FEW_LEFT_MAX` (default 5), the highest number of units shown as "Only a few left".

## 17. Updating the deployed server to the master refinement version (24 December 2026)

No new service and no new secret. In this order:

1. Back up the Supabase database (Database, Backups, or `pg_dump`). Migration `0005` cannot be undone by `alembic downgrade`: go back with the backup.
2. In Render, Environment, set `ITERRA_OWNER_EMAIL` to the address of your Iterra account. That account must have a confirmed address, so e-mail codes or Google sign-in must be on (section 15). Without this variable the first address of `ITERRA_MODERATOR_EMAILS` is the owner.
3. Deploy the backend. Migration `0005_discovery_and_moderation` runs by itself at the start (`alembic upgrade head`). A server on an older version runs the missing migrations first, in order.
4. Open `/health/ready`, then a listing you know: nothing about it has changed.
5. Build and give out the new APK (same command as in section 15). `google-services.json` and the Android configuration do not change.
6. Sign in with the owner's account, open Settings, then Moderation: the desk shows.

`ITERRA_MODERATOR_EMAILS` is now for helpers. They read reports, dismiss them, warn, limit an account and remove a listing. Only the owner suspends, disables, gives an account back, answers appeals and reads the log. If the variable already held several addresses, all but the owner lose those powers.

The APK already installed keeps working, with one limit: it cannot reserve a listing that has sizes or colors, because it does not say which one. It gets an error, and no stock changes. The new APK also works with the old server, without the new pages.

Optional settings, both JSON: `ITERRA_RECOMMENDATION_WEIGHTS` and `ITERRA_SIMILARITY_WEIGHTS`. To compare settings on a copy of your data, run `python -m scripts.evaluate_recommendations` in `iterra_backend`.
