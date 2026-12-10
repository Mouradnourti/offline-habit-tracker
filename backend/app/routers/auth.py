import logging

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy.orm import Session

from app import crud, models, schemas
from app.core.config import settings
from app.core.deps import current_user
from app.core.ratelimit import limit_auth
from app.core.security import (
    create_access_token,
    create_refresh_token,
    create_reset_token,
    decode_refresh_token,
    decode_reset_token,
    hash_password,
    verify_password,
)
from app.db.session import get_db

log = logging.getLogger("auth")
router = APIRouter(prefix="/auth", tags=["auth"], dependencies=[Depends(limit_auth)])


def _tokens(user_id: str) -> schemas.TokenOut:
    return schemas.TokenOut(
        access_token=create_access_token(user_id), refresh_token=create_refresh_token(user_id)
    )


@router.post("/register", response_model=schemas.TokenOut, status_code=status.HTTP_201_CREATED)
def register(body: schemas.Credentials, db: Session = Depends(get_db)):
    if crud.get_user_by_email(db, body.email):
        raise HTTPException(status.HTTP_409_CONFLICT, "Email already registered")
    user = crud.create_user(db, body.email, hash_password(body.password))
    return _tokens(str(user.id))


@router.post("/login", response_model=schemas.TokenOut)
def login(body: schemas.Credentials, db: Session = Depends(get_db)):
    user = crud.get_user_by_email(db, body.email)
    if user is None or not verify_password(body.password, user.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Wrong email or password")
    return _tokens(str(user.id))


@router.post("/refresh", response_model=schemas.TokenOut)
def refresh(body: schemas.RefreshIn, db: Session = Depends(get_db)):
    """Trade a valid refresh token for a fresh access + refresh pair."""
    sub = decode_refresh_token(body.refresh_token)
    user = None
    if sub:
        try:
            import uuid

            user = crud.get_user(db, uuid.UUID(sub))
        except ValueError:
            user = None
    if user is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid refresh token")
    return _tokens(str(user.id))


@router.post(
    "/password-reset/request", response_model=schemas.ResetRequestOut, status_code=status.HTTP_202_ACCEPTED
)
def request_reset(body: schemas.ResetRequestIn, db: Session = Depends(get_db)):
    """Always answers 202 so it cannot be used to discover which emails are registered.

    There is no mail server here: the token is written to the server log, where an
    operator (or a real mailer wired in later) picks it up.
    """
    out = schemas.ResetRequestOut()
    user = crud.get_user_by_email(db, body.email)
    if user is not None:
        token = create_reset_token(str(user.id), user.password_hash)
        log.warning("password reset token for %s: %s", user.email, token)
        if settings.dev_return_reset_token:
            out.reset_token = token
    return out


@router.post("/password-reset/confirm", status_code=status.HTTP_204_NO_CONTENT)
def confirm_reset(body: schemas.ResetConfirmIn, db: Session = Depends(get_db)):

    # The token names the user, but is only valid against that user's current hash.
    from app.core.security import _decode  # local: need `sub` before checking the hash

    payload = _decode(body.token, "reset")
    user = None
    if payload:
        import uuid

        try:
            user = crud.get_user(db, uuid.UUID(payload["sub"]))
        except (ValueError, KeyError):
            user = None
    if user is None or decode_reset_token(body.token, user.password_hash) is None:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Invalid or expired reset token")
    user.password_hash = hash_password(body.new_password)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/delete-account", status_code=status.HTTP_204_NO_CONTENT)
def delete_account(
    body: schemas.DeleteAccountIn,
    user: models.User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Permanently removes the account and all of its synced data."""
    if not verify_password(body.password, user.password_hash):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Wrong password")
    crud.delete_user_and_data(db, user.id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
