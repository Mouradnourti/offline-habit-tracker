import uuid
from datetime import date

from pydantic import AwareDatetime, BaseModel, ConfigDict, EmailStr, Field


# ---- auth ----
class Credentials(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"


# ---- sync ----
class HabitRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str = Field(max_length=200)
    description: str = ""
    frequency: str = "daily"
    color: int = 0
    created_at: AwareDatetime
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class HabitLogRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    habit_id: uuid.UUID
    date: date
    completed: bool = False
    note: str = ""
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class PushRequest(BaseModel):
    habits: list[HabitRecord] = []
    logs: list[HabitLogRecord] = []


class Conflicts(BaseModel):
    """Server versions that beat the client's version under last-write-wins."""

    habits: list[HabitRecord] = []
    logs: list[HabitLogRecord] = []


class PushResponse(BaseModel):
    applied_habits: list[uuid.UUID] = []
    applied_logs: list[uuid.UUID] = []
    conflicts: Conflicts = Conflicts()
    rejected: list[uuid.UUID] = []  # invalid: foreign id, or log whose habit is unknown


class PullResponse(BaseModel):
    habits: list[HabitRecord]
    logs: list[HabitLogRecord]
    # Cursor to send as `since` next time (max server_modified_at seen, or `since` if none).
    server_time: AwareDatetime | None
