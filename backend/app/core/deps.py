import uuid

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app import crud, models
from app.core.security import decode_access_token
from app.db.session import get_db

bearer = HTTPBearer(auto_error=False)


def current_user(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> models.User:
    unauthorized = HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or missing token")
    if creds is None:
        raise unauthorized
    sub = decode_access_token(creds.credentials)
    try:
        user = crud.get_user(db, uuid.UUID(sub)) if sub else None
    except ValueError:
        user = None
    if user is None:
        raise unauthorized
    return user
