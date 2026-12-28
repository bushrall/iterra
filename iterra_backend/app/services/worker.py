"""The background loop: expiry, push delivery and clean-up.

One daemon thread per server process, with its own database sessions. It
sleeps until there is something to do and is woken as soon as a request has
stored a notification. Everything it does is idempotent and lives in the
database, so a restart, or a free Render instance falling asleep, only delays
the work. Correctness never depends on it: expired offers and reservations
are also refused by every request (see ExpiryService).
"""

import logging
import threading
from collections.abc import Callable

from sqlalchemy import event
from sqlalchemy.orm import Session, sessionmaker

from app.core.clock import utcnow
from app.core.config import Settings
from app.models.notification import NotificationRecord
from app.services.cleanup_service import CleanupService
from app.services.community_links import CommunityLinks
from app.services.expiry_service import ExpiryService
from app.services.image_storage import CloudinaryImageStorage, ImageStorage
from app.services.push_queue import PushQueue
from app.services.push_sender import PushSender, create_push_sender

logger = logging.getLogger("iterra.worker")

CLEANUP_EVERY_SECONDS = 6 * 3600


class Worker:
    def __init__(
        self,
        sessions: sessionmaker[Session],
        settings: Settings,
        *,
        sender: PushSender | None = None,
        storage: Callable[[], ImageStorage] | None = None,
    ) -> None:
        self._sessions = sessions
        self._settings = settings
        self._sender = sender if sender is not None else create_push_sender(settings)
        self._storage = storage or (lambda: CloudinaryImageStorage(settings))
        self._can_delete_photos = storage is not None or settings.cloudinary_configured
        self._wake = threading.Event()
        self._stop = threading.Event()
        self._last_cleanup = None
        self._thread = threading.Thread(target=self._loop, name="iterra-worker", daemon=True)

    def start(self) -> None:
        event.listen(self._sessions, "after_flush", self._note_new_notifications)
        event.listen(self._sessions, "after_commit", self._wake_if_needed)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()
        self._wake.set()
        self._thread.join(timeout=10)
        event.remove(self._sessions, "after_flush", self._note_new_notifications)
        event.remove(self._sessions, "after_commit", self._wake_if_needed)

    @staticmethod
    def _note_new_notifications(session: Session, _context) -> None:
        if any(isinstance(row, NotificationRecord) for row in session.new):
            session.info["has_notifications"] = True

    def _wake_if_needed(self, session: Session) -> None:
        if session.info.pop("has_notifications", False):
            self._wake.set()

    def _loop(self) -> None:
        while not self._stop.is_set():
            self._wake.clear()
            self.run_once()
            self._wake.wait(self._seconds_to_sleep())

    def run_once(self) -> None:
        """One round. A failing step is logged and does not stop the others."""
        self._step("expiry", lambda db: ExpiryService(db).run())
        self._step("push", lambda db: PushQueue(db, self._sender).deliver())
        now = utcnow()
        if self._last_cleanup is None or (now - self._last_cleanup).total_seconds() >= CLEANUP_EVERY_SECONDS:
            self._last_cleanup = now
            self._step("clean-up", lambda db: CleanupService(db).forget_old_rows())
            self._step("community links", lambda db: CommunityLinks(db).renew())
            if self._can_delete_photos and self._settings.unused_photo_days > 0:
                days = self._settings.unused_photo_days
                self._step("photo clean-up", lambda db: CleanupService(db).delete_unused_photos(self._storage, days=days))

    def _step(self, name: str, work: Callable[[Session], object]) -> None:
        try:
            with self._sessions() as db:
                work(db)
        except Exception:  # noqa: BLE001  (the loop must survive a database outage)
            logger.exception("Background %s failed; it will run again.", name)

    def _seconds_to_sleep(self) -> float:
        interval = self._settings.worker_interval_seconds
        try:
            with self._sessions() as db:
                due = PushQueue(db, self._sender).next_due()
        except Exception:  # noqa: BLE001
            return interval
        if due is None:
            return interval
        return min(interval, max(1.0, (due - utcnow()).total_seconds()))
