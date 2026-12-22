# Iterra architecture

## Overview

```
Flutter app (Android)                                   Server (Render)
 screens  lib/editorial/screens (main), lib/features (original MVP design)
   │ watch / read
 controllers  ListingCubit (flutter_bloc) + ChangeNotifier controllers (provider)
   │
 repositories lib/data/repositories  ── in-memory view of what the server said
   │
 lib/data/remote: IterraApi, ListingApiService, ImageUploadApi
   │  one AuthClient (adds the session token)
   └──────────────── HTTPS, JSON ───────────────►  routers   app/routers
 SQLite: drafts and their photos                   services  app/services (rules, transactions)
 SharedPreferences: session, settings, searches    repositories app/repositories (SQL only)
                                                   models    app/models + migrations/ (Alembic)
                                                      │            │             │
                                                  PostgreSQL   Cloudinary   Firebase Cloud
                                                  (Supabase)   (photos)     Messaging (push)
```

The backend is the source of truth. The app never decides that an offer is accepted, an item reserved or a handover done: it asks, and shows the answer.

## Live app and demo data

`main.dart` starts `IterraApp(live: LiveBackend())`. Everything then runs on the server.

`IterraApp()` without `live` keeps the original demo data. Only the older tests and the screenshot tools use it, which is why `lib/data/mock/` still exists. Screens ask `context.isLive` (`lib/app/app_mode.dart`) in the few places where the two differ. A release build never shows demo data.

| Feature | Common interface | Live implementation |
|---|---|---|
| Session | `SessionController` | `LiveSessionController` |
| Chat, offers, reservations, meetings | `ConversationsController` | `LiveConversationsController` |
| Handover | `HandoverController` | `LiveHandoverController` |
| Reviews, favourites, history, notifications, reports | their controllers | `lib/features/account/live_activity_controllers.dart` |
| Keeping everything up to date | none | `lib/app/live_sync.dart` |

## Decisions

| Decision | Why |
|---|---|
| No GetIt, no second state library | `lib/app/app_dependencies.dart` already creates every object once and passes it by constructor. A service locator would hide dependencies without adding anything. |
| Opaque session tokens, not JWT | A log-out or a password change must end a session at once. The server stores only the SHA-256 of a token. Passwords use scrypt with a random salt. |
| Chat by polling (4 s in an open chat, 30 s elsewhere) plus push | The free Render instance sleeps and may restart, which cuts WebSockets. Polling resumes by itself and asks only for what is new. |
| Accepting an offer does not reserve the item | It agrees on a price. The buyer then reserves for 24 hours. Two buyers can therefore negotiate, and only the first to reserve holds the item. |
| Row locks on PostgreSQL, plus unique indexes | Two simultaneous requests cannot both reserve an item, use a code or review twice. The database refuses even if the code had a mistake. |
| Expiry checked on every request, and by a background loop | A free instance sleeps. The loop sends the notification; the check makes sure that an expired offer is never accepted, even if the loop did not run. |
| Push queue in the `notifications` table | A failed delivery is retried with growing pauses, and survives a restart. |
| Safe repeats | Messages, offers and publications carry a client id. Sending the same one again after a lost answer returns the first result. |
| Session token in the app's private preferences | Other apps cannot read them and backups are disabled. Android's keystore would need another plugin; it only adds protection on a rooted phone. |
| Remote Config not added | Nothing in the app needs a value changed without a release, and it cannot be tested without access to the Firebase project. The server settings below cover limits and durations. |

## The life of a deal

```
listing active ─ buyer opens a conversation ─ offer (48 h) ─ counteroffer … ─ accepted (price agreed)
      ▲                                                                             │ buyer reserves
      │  cancelled, or 24 h without a meeting                                       ▼
      └──────────────────────────────────────────────────────────── reserved ─ meeting agreed (≤ 7 days)
                                                                                    │ one-time code
                                                                                    ▼
                                                      sold ─ handover recorded ─ one review each
```

- Handover code: six digits, stored only as a keyed hash, valid 10 minutes, 3 attempts, one use. One person shows it and only the other can type it.
- Reviews need a completed handover, one per person. Ratings are calculated from them, never typed in.

Rules: `iterra_backend/app/services/deal_service.py`. Expiry: `expiry_service.py`.

## Errors

The server answers `{"detail": "...", "code": "offer_expired"}`. The app translates the code in `lib/core/l10n/strings/error_strings.dart`; it never shows the server's own text. Internal errors are logged on the server without passwords, tokens or codes.

## Privacy

- A public profile has a name, username, wilaya, description, photo, listings and reviews. The e-mail address is only in `GET /me`.
- Conversations, meeting places and codes are readable only by their two participants. Anyone else receives 404, so not even their existence is revealed.
- Closing an account erases the name, e-mail, photo and description, and signs out every phone. The other person keeps their side of the history.
