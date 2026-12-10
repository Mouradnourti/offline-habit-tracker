from fastapi import APIRouter, Depends
from pydantic import AwareDatetime
from sqlalchemy.orm import Session

from app import crud, models, schemas
from app.core.deps import current_user
from app.core.ratelimit import limit_sync
from app.db.session import get_db

router = APIRouter(prefix="/sync", tags=["sync"], dependencies=[Depends(limit_sync)])


@router.get("", response_model=schemas.PullResponse)
def pull(
    since: AwareDatetime | None = None,
    user: models.User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """All of the caller's records (incl. soft-deleted) modified on the server after `since`."""
    return crud.pull_changes(db, user.id, since)


@router.post("", response_model=schemas.PushResponse)
def push(
    body: schemas.PushRequest,
    user: models.User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Apply a batch of local changes with last-write-wins resolution."""
    return crud.apply_push(db, user.id, body)
