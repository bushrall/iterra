# Tests

## Run them

```bash
cd iterra_backend && pytest                      # add ITERRA_TEST_POSTGRES_URL for the PostgreSQL ones
cd iterra_app && flutter analyze && flutter test  # no server, no network
```

End to end, with the complete app and the real backend code. The tests start the server themselves, on a temporary database with a stand-in for Cloudinary, so nothing real is touched:

```bash
cd iterra_app
flutter test test/live --dart-define=BACKEND_PYTHON=<absolute path>/iterra_backend/.venv/bin/python
#   add  --dart-define=CAPTURE_LIVE=<folder>  to keep pictures of the screens
```

On Windows the path ends with `.venv\Scripts\python.exe`. Setting the environment variable `E2E_DATABASE_URL` runs the same tests on an empty PostgreSQL database.

## Results

24 December 2026, master refinement version:

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| Flutter unit and widget tests | 190 and 122 passed |
| Backend tests, PostgreSQL ones included | 533 passed, none skipped |
| End to end (`test/live`): sizes, discovery, moderation, and every earlier journey | 44 of 44 passed |
| Release APK on an Android 13 emulator, new backend | Installed over the earlier version. Signed in, home, a listing with sizes, the owner's desk and Picked for You opened. No crash |

### Earlier versions

21 and 22 December 2026, Flutter 3.50.2 and Python 3.13:

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| Flutter unit and widget tests | 259 passed; opt-in groups skipped |
| Backend tests, PostgreSQL ones included | 331 passed, none skipped |
| Two people, registration to review (15 steps) | Passed on SQLite and on PostgreSQL |
| Account cases | 3 of 3 passed |
| Error cases: expired offer, two buyers for one item, wrong codes, lost connection in chat and while publishing | 5 of 5 passed |
| Every page in English, French and Arabic, small phone and dark theme | 4 of 4 passed. One Arabic run failed at the time limit of the script that started it, while other work was running; the same test passed when run again alone |
| Release APK built for the deployed address | Built, installed and opened on an Android 11 emulator |
| Release build against the new backend on the same emulator | Registered, browsed, opened an item, exchanged messages with a second account, closed and reopened: still signed in, no crash |

On the emulator, offers, reservations, the handover, choosing photos from the gallery and push were not tried. The first three are covered by the end-to-end tests.

What these tests do not cover: a physical phone, the real Cloudinary account, real push delivery and the deployed server. The checklist below does.

## Final checklist, by hand

Do this after the deployment, with two phones (A and B) and the release APK. If an older Iterra is installed, uninstall it first: the new APK is signed on another computer, and Android refuses to install it over the old one. Drafts on that phone are lost. Use test names and test photos.

| # | Step | Expected |
|---|---|---|
| 1 | Open `/health/ready` in a browser | The database answers |
| 2 | A and B register with different e-mails | Both reach Home |
| 3 | Close A's app completely and open it again | Still signed in |
| 4 | A allows notifications and publishes an item with 3 photos | "It's live", and the photos show on the item page |
| 5 | B searches for a word of the title | The item is found |
| 6 | B writes to A while A's app is in the background | A receives a push (needs the Firebase key). Tapping it opens the chat |
| 7 | B makes an offer, A answers with a counteroffer, B accepts | Both see the same agreed price |
| 8 | B reserves | Both see "Reserved"; a third account cannot reserve |
| 9 | B suggests a place and time, A agrees | The meeting shows on both phones, and nowhere public |
| 10 | A shows the code, B types a wrong one, then the right one | Refused, then confirmed on both phones |
| 11 | Both leave a review | It shows on the other's public profile |
| 12 | Turn off the network, send a message, turn it on, tap "Not sent" | The message arrives once |
| 13 | Turn off the network while publishing, close the app, reopen, retry from Drafts | The item is published once |
| 14 | Switch to French, then Arabic | Every text changes; Arabic reads from the right and prices read normally |
| 15 | Log out on A | Welcome page; Back does not return to the account |
