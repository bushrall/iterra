# Iterra

Iterra is a second-hand marketplace for Algeria, built as an ENSIA Mobile Development project. Buyers browse pre-loved items near them, chat and negotiate, reserve, meet, and confirm the exchange in person with a one-time handover code. Sellers publish listings with real photos. Prices are in DZD, and the app is available in English, French and Arabic (right-to-left), in light and dark themes.

The repository contains:

- `iterra_app/`: the Android app (Flutter).
- `iterra_backend/`: the REST API (FastAPI) for accounts, listings, photos, chat, offers, reservations, handovers, reviews and notifications.
- `docs/`: [architecture](docs/ARCHITECTURE.md), [configuration](docs/ENVIRONMENT.md), [requirements and evidence](docs/REQUIREMENTS.md), [tests and final checklist](docs/TESTING.md).

**https://iterra-sprint1.onrender.com** (Render free plan, Supabase PostgreSQL, Cloudinary) still runs the Sprint 1 backend. This version of the app needs the new backend: deploy it first, as described in section 14 of [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md).

---

## 1. Features

Everything below runs on the server and is shared between phones, except where the table says "phone".

| Area | Details |
|---|---|
| Accounts | Register, log in, stay signed in, log out, change the password, close the account, download your data |
| Profiles | Public name, wilaya, photo, listings and verified reviews. Contact details are never public |
| Listings | Publish with up to 8 photos and category details, edit, remove, search and filter the whole catalogue |
| Photos | Checked from their content, resized, stored on Cloudinary through the server; unused ones are deleted after 30 days |
| Chat | Text and photos, read marks, blocking, resending after a lost connection without duplicates |
| Offers | Offer, counteroffer, accept, decline, withdraw; valid 48 hours |
| Reservations and meetings | The buyer holds the item for 24 hours at the agreed price; the two agree on a place and time |
| Verified handover | A one-time six-digit code, valid 10 minutes, 3 attempts |
| Reviews | One each, only after a completed handover |
| Notifications | Created by the server for each event, listed in the app, and pushed with Firebase when its key is set on the server |
| Drafts (phone) | Drafts, their photos and publish keys are kept in SQLite and survive restarts |
| Settings (phone) | Language (English, French, Arabic right-to-left), light or dark theme, saved searches |

The original MVP design is still in the code (`--dart-define=ITERRA_DESIGN=legacy`); the editorial design is the main one.

## 2. Technology stack

| Part | Technologies |
|---|---|
| Mobile app | Flutter 3.50 (Dart 3.14), Material 3, `provider`, `flutter_bloc` (listing Cubit), `go_router`, `http`, `sqflite`, `shared_preferences`, `image_picker`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Backend | Python 3.14, FastAPI, SQLAlchemy 2, Alembic, psycopg 3, pydantic-settings, Cloudinary SDK, uvicorn |
| Hosting | Render (web service, free plan), Supabase (PostgreSQL), Cloudinary (images), Firebase (FCM) |

## 3. Architecture

Screens watch controllers, controllers use repositories, repositories call the REST API. The server applies every rule in its services and stores the result in PostgreSQL. Diagram, decisions and the life of a deal: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

The app only knows the public backend URL, set at build time with `API_BASE_URL`. Database, Cloudinary and Firebase credentials exist only on the server.

## 4. Directory structure

```
.
├── README.md                 this file
├── DEPLOYMENT_GUIDE.md       deploying the backend on Render + Supabase + Cloudinary
├── render.yaml               Render Blueprint for the backend
├── docs/                     architecture, configuration, evidence, tests
├── iterra_app/               Flutter app
│   ├── lib/
│   │   ├── app/              app widget, dependencies, router, legacy theme
│   │   ├── core/             config (API URL), localisation, notifications, utilities
│   │   ├── data/             models, repositories, remote API, SQLite, photos, demo data
│   │   ├── editorial/        editorial redesign: tokens, widgets, screens
│   │   ├── features/         feature screens and controllers (legacy design and shared flows)
│   │   └── shared/widgets/   reusable components
│   ├── test/                 unit, widget, live and screenshot tests
│   ├── assets/               fonts (with licences) and images
│   ├── screenshots/editorial captures of the editorial design
│   ├── scripts/build_deployed_apk.ps1
│   └── README.md             detailed developer guide for the app
└── iterra_backend/           FastAPI backend
    ├── app/                  routers, services, repositories, models, schemas, core
    ├── migrations/           Alembic migrations (PostgreSQL schema)
    ├── tests/                pytest suite
    ├── scripts/              Cloudinary duplicate-upload probe (manual check)
    ├── docs/                 manual verification notes
    ├── .env.example          configuration template (no real values)
    └── README.md             backend reference (endpoints, schema, configuration)
```

## 5. Prerequisites

- **Flutter 3.50.x with Dart 3.14.x** (`flutter --version`). Older Flutter versions do not satisfy `sdk: ^3.14.0`.
- Android SDK with an emulator or a device. `compileSdk` is 37 (required by `flutter_local_notifications`); the Android Gradle build uses JDK 17.
- **Python 3.14** for the backend (3.13 also works for local development).
- Optional, for uploads: a Cloudinary account. Optional, for PostgreSQL: a Supabase project.

## 6. Install dependencies

```bash
# App
cd iterra_app
flutter pub get

# Backend (use a virtual environment)
cd iterra_backend
python -m venv .venv
.venv\Scripts\activate            # Windows (macOS/Linux: source .venv/bin/activate)
pip install -r requirements-dev.txt
```

## 7. Configure the backend URL

The app reads the backend address at build time from the `API_BASE_URL` define (`iterra_app/lib/core/config/api_config.dart`). Without it, the app uses `http://10.0.2.2:8000`, which is the development computer as seen from the Android emulator.

| Target | Define |
|---|---|
| Deployed backend | `--dart-define=API_BASE_URL=https://iterra-sprint1.onrender.com` |
| Local backend, Android emulator | none (default `http://10.0.2.2:8000`) |
| Local backend, phone on the same Wi-Fi | `--dart-define=API_BASE_URL=http://<computer-LAN-IP>:8000` |

No secret belongs in the app: the value is compiled into the APK.

## 8. Run the backend

```bash
cd iterra_backend
copy .env.example .env      # optional: fill in Cloudinary values to enable uploads
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Without a `DATABASE_URL`, the server uses a local SQLite file (`data/iterra.db`). Check `http://127.0.0.1:8000/health` (`{"status":"ok"}`) and `http://127.0.0.1:8000/docs`. Without Cloudinary values the server still runs, and `POST /uploads/images` answers 503. See `iterra_backend/README.md` for every setting and `DEPLOYMENT_GUIDE.md` for Render and Supabase.

## 9. Run the app

```bash
cd iterra_app
flutter run --dart-define=API_BASE_URL=https://iterra-sprint1.onrender.com   # deployed backend
flutter run                                                                 # local backend on the emulator
```

The free Render service sleeps after 15 minutes without traffic; the first request can take up to about a minute, and the app retries automatically during that time.

## 10. Run the tests

```bash
# App
cd iterra_app
flutter analyze
flutter test

# Backend
cd iterra_backend
pytest
```

Results, the two-person end-to-end tests and the final checklist for real phones: [docs/TESTING.md](docs/TESTING.md).

## 11. Build the Android APK

From `iterra_app/`, in PowerShell:

```powershell
.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://iterra-sprint1.onrender.com -Mode debug
```

The script refuses non-HTTPS, localhost, emulator and LAN addresses, checks that Flutter 3.50.x / Dart 3.14.x is used (pass `-Flutter <path to flutter>` if it is not at `C:\src\flutter\bin\flutter.bat`), and writes `build\deployed\Iterra_debug_iterra-sprint1.onrender.com.apk`. `-Mode release` builds a smaller, optimised APK. The project has no production keystore, so both modes are signed with the Android debug key: they install on any device but are not Play-Store releases.

Equivalent plain command:

```bash
flutter build apk --debug --dart-define=API_BASE_URL=https://iterra-sprint1.onrender.com
```

Package name: `dz.iterra.iterra`. App name: Iterra.

## 12. Known limitations

Listed in [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md), with what is needed to lift each one.
