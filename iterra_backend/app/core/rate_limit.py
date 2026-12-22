"""A small in-memory rate limit: uploads per account, logins per address.

Good enough to stop a runaway loop or casual abuse on one small server; not a
security boundary (it resets on restart and is per process). Password guessing
is stopped by the lock of each account, which is stored in the database.
"""

from __future__ import annotations

import threading
import time
from collections import deque
from collections.abc import Callable


class RateLimiter:
    def __init__(self, limit: int, window_seconds: float, clock: Callable[[], float] = time.monotonic) -> None:
        self._limit = limit
        self._window = window_seconds
        self._clock = clock
        self._hits: dict[str, deque[float]] = {}
        self._lock = threading.Lock()

    def try_acquire(self, key: str, count: int = 1) -> bool:
        """Records `count` hits for `key` if they fit in the window."""
        if self._limit <= 0:
            return True
        now = self._clock()
        with self._lock:
            hits = self._hits.setdefault(key, deque())
            while hits and now - hits[0] >= self._window:
                hits.popleft()
            if len(hits) + count > self._limit:
                return False
            hits.extend([now] * count)
            # Forget idle clients so the dict does not grow forever.
            if len(self._hits) > 10_000:
                for k in [k for k, v in self._hits.items() if not v]:
                    del self._hits[k]
            return True
