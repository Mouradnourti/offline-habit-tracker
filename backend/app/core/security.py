import hashlib
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt

from app.core.config import settings


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def verify_password(password: str, hashed: str) -> bool:
    try:
        return bcrypt.checkpw(password.encode(), hashed.encode())
    except ValueError:
        return False


def _encode(claims: dict, ttl: timedelta) -> str:
    exp = datetime.now(timezone.utc) + ttl
    return jwt.encode({**claims, "exp": exp}, settings.jwt_secret, algorithm=settings.jwt_algorithm)


def _decode(token: str, typ: str) -> dict | None:
    """Decode and require the token type. Tokens issued before `typ` existed count as access."""
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
    except jwt.PyJWTError:
        return None
    if payload.get("typ", "access") != typ:
        return None
    return payload


def create_access_token(user_id: str) -> str:
    return _encode({"sub": user_id, "typ": "access"}, timedelta(minutes=settings.jwt_expire_minutes))


def decode_access_token(token: str) -> str | None:
    payload = _decode(token, "access")
    return payload.get("sub") if payload else None


def create_refresh_token(user_id: str) -> str:
    return _encode({"sub": user_id, "typ": "refresh"}, timedelta(days=settings.refresh_expire_days))


def decode_refresh_token(token: str) -> str | None:
    payload = _decode(token, "refresh")
    return payload.get("sub") if payload else None


def _fingerprint(password_hash: str) -> str:
    return hashlib.sha256(password_hash.encode()).hexdigest()[:16]


def create_reset_token(user_id: str, password_hash: str) -> str:
    """One-time: bound to the current password hash, so it dies once the password changes."""
    return _encode(
        {"sub": user_id, "typ": "reset", "pwf": _fingerprint(password_hash)},
        timedelta(minutes=settings.reset_expire_minutes),
    )


def decode_reset_token(token: str, password_hash: str) -> str | None:
    payload = _decode(token, "reset")
    if not payload or payload.get("pwf") != _fingerprint(password_hash):
        return None
    return payload.get("sub")
