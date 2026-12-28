# Requirements and evidence

"Two people" is `iterra_app/test/live/two_people_test.dart`: two complete running apps, through the real backend code. "Trouble" and "Account" are `trouble_test.dart` and `account_test.dart` in the same folder. App paths start at `iterra_app/lib/`, server paths at `iterra_backend/`.

| Feature | Main files | Verified by |
|---|---|---|
| Register, log in, log out, password change, closing the account | `features/onboarding/presentation/controllers/live_session_controller.dart`, `editorial/screens/onboarding/`, `editorial/screens/profile/ed_edit_account_screens.dart`; `app/services/user_service.py`, `app/core/security.py` | `tests/test_accounts.py`; Two people 1 and 2; Account |
| Staying signed in after a restart, session ended elsewhere | `data/local/session_local_data_source.dart`, `data/remote/auth_client.dart` | Account |
| Profiles, only your own can be edited, verified reputation | `editorial/screens/product/ed_seller_screen.dart`, `editorial/screens/profile/`; `app/routers/users.py` | `tests/test_accounts.py`; Two people 14; Account |
| Publishing with several photos, editing, removing | `features/sell/`, `editorial/screens/sell/`, `editorial/screens/product/ed_edit_listing_screen.dart`; `app/services/listing_service.py` | `tests/test_listings.py`; Two people 3; Trouble |
| Search and filters on the whole catalogue | `features/search/`, `data/repositories/listing_repository.dart`; `app/repositories/listing_repository.py` | `tests/test_listings.py`; Two people 4 |
| Conversations, read marks, photos, earlier messages | `features/messages/presentation/controllers/live_conversations_controller.dart`, `editorial/screens/messages/`; `app/services/conversation_service.py` | `tests/test_deals.py`; Two people 5; Trouble |
| Offers and counteroffers | the same, and `features/messages/presentation/widgets/deal_sheets.dart`; `app/services/deal_service.py` | `tests/test_deals.py`; Two people 6 to 8; Trouble |
| Reservations, meetings, no double booking | `editorial/screens/saved/`; `deal_service.py`, `expiry_service.py` | `tests/test_deals.py`, `tests/test_concurrency.py`; Two people 9 and 10; Trouble |
| Handover with a one-time code | `features/handover/`, `editorial/screens/handover/`; `deal_service.py` | `tests/test_deals.py`, `tests/test_concurrency.py`; Two people 11 and 12; Trouble |
| Reviews after a handover | `editorial/screens/handover/`; `deal_service.py` | `tests/test_deals.py`; Two people 13 and 14 |
| Notifications | `core/notifications/`, `app/live_sync.dart`; `app/services/notification_service.py`, `push_queue.py`, `push_sender.py` | `tests/test_background.py`; Two people 15. Real delivery to a phone: **not verified**, see below |
| Favourites, blocking, reports, data download | `features/account/live_activity_controllers.dart`; `app/routers/users.py` | `tests/test_accounts.py` |
| Cloudinary: checks, repeats, deletion | `data/photos/`; `app/services/image_storage.py`, `cleanup_service.py` | `tests/test_uploads.py`, `test_cloudinary_*.py`, `test_background.py`, with a local stand-in; Trouble |
| Drafts and interrupted uploads | `data/local/`, `features/sell/` | `test/unit/draft_local_database_test.dart`, `test/widget/drafts_persistence_journeys_test.dart`; Trouble |
| Database migrations | `migrations/versions/` | `tests/test_migrations.py`, on SQLite and PostgreSQL |
| English, French, Arabic, small phones, dark theme | `core/l10n/`, `editorial/` | `test/live/languages_test.dart` opens every live page |

## Not possible without you

| Missing | Effect | What is needed |
|---|---|---|
| Firebase service-account key on the server | Notifications appear inside the app, but no push is sent | Create the key in Firebase, paste it in Render (never in the code) |
| An e-mail provider | No "forgot password" e-mail and no address verification. The app says so | An account with a provider and a sender address |
| A Google OAuth client | "Continue with Google" is hidden | An OAuth client for `dz.iterra.iterra` |
| Approval to deploy | The public server still runs the Sprint 1 code | See the deployment guide, section 14 |

## Known limits

- Items published before accounts existed have no owner. They stay visible, and nobody can be contacted about them.
- Editing a listing covers the title, price, description, condition and offers. Photos and category details are fixed after publication.
- The handover uses the six digits, typed by hand. There is no QR scanning.
- Chat is refreshed every 4 seconds, not instantly.
- Rate limits are kept in memory: they start again when the server restarts, and count per instance.
- Saved searches count new matches when the app is open. They send no push.
- Sharing copies a text. There is no public web page for an item.
- The text of a draft follows the account; its photos stay on the phone that took them until it is published.
- A listing published without sizes or colors cannot get them later.
- The APK is signed with the debug key and is not ready for the Play Store. Android only.
