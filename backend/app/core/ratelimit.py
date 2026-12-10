import time
from collections import defaultdict, deque

from fastapi import HTTPException, Request, status

from app.core.config import settings


class RateLimiter:
    """Sliding-window limiter, in memory (per process). Fine for one instance;
    use Redis or a gateway limiter when running several."""

    def __init__(self, clock=time.monotonic):
        self._clock = clock
        self._hits: dict[str, deque[float]] = defaultdict(deque)

    def allow(self, key: str, limit: int, window: float = 60.0) -> bool:
        now = self._clock()
        q = self._hits[key]
        while q and q[0] <= now - window:
            q.popleft()
        if len(q) >= limit:
            return False
        q.append(now)
        return True

    def reset(self) -> None:
        self._hits.clear()


limiter = RateLimiter()


def _client(request: Request) -> str:
    return request.client.host if request.client else "unknown"


def limit_auth(request: Request) -> None:
    if settings.rate_limit_enabled and not limiter.allow(
        f"auth:{_client(request)}:{request.url.path}", settings.auth_rate_per_minute
    ):
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many attempts, slow down")


def limit_sync(request: Request) -> None:
    # Keyed by client address + bearer token prefix so one device cannot starve another user.
    token = request.headers.get("authorization", "")[-16:]
    if settings.rate_limit_enabled and not limiter.allow(
        f"sync:{_client(request)}:{token}", settings.sync_rate_per_minute
    ):
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, "Too many sync requests")
