import uuid
from datetime import date

from pydantic import AwareDatetime, BaseModel, ConfigDict, EmailStr, Field


# ---- auth ----
class Credentials(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)


class TokenOut(BaseModel):
    access_token: str
    refresh_token: str | None = None
    token_type: str = "bearer"


class RefreshIn(BaseModel):
    refresh_token: str


class ResetRequestIn(BaseModel):
    email: EmailStr


class ResetRequestOut(BaseModel):
    detail: str = "If that account exists, a reset link was sent."
    reset_token: str | None = None  # only when DEV_RETURN_RESET_TOKEN=true


class ResetConfirmIn(BaseModel):
    token: str
    new_password: str = Field(min_length=8, max_length=128)


class DeleteAccountIn(BaseModel):
    password: str


# ---- sync ----
class HabitRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str = Field(max_length=200)
    description: str = ""
    frequency: str = "daily"
    color: int = 0
    kind: str = Field(default="check", max_length=16)
    target: int = Field(default=1, ge=1, le=100000)
    unit: str = Field(default="", max_length=32)
    category: str = Field(default="", max_length=64)
    icon: str = Field(default="", max_length=16)
    sort_order: int = 0
    archived_at: AwareDatetime | None = None
    after_habit_id: str | None = Field(default=None, max_length=36)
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
    value: int = Field(default=0, ge=0, le=1000000)
    skipped: bool = False
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class GoalRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    habit_id: uuid.UUID | None = None
    title: str = Field(max_length=200)
    unit: str = Field(default="", max_length=32)
    target_value: int = Field(default=1, ge=1, le=10000000)
    deadline: date | None = None
    created_at: AwareDatetime
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class CardRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    deck: str = Field(default="", max_length=64)
    front: str = Field(max_length=4000)
    back: str = Field(max_length=4000)
    ease: int = Field(default=250, ge=100, le=1000)
    interval_days: int = Field(default=0, ge=0, le=100000)
    reps: int = Field(default=0, ge=0, le=100000)
    lapses: int = Field(default=0, ge=0, le=100000)
    due: date
    created_at: AwareDatetime
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class MarkRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    subject: str = Field(max_length=100)
    title: str = Field(default="", max_length=200)
    score: float = Field(ge=0, le=1000000)
    max_score: float = Field(default=100, gt=0, le=1000000)
    weight: int = Field(default=1, ge=1, le=100)
    date: date
    created_at: AwareDatetime
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class LessonRecord(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    subject: str = Field(max_length=100)
    weekday: int = Field(ge=1, le=7)
    start_min: int = Field(ge=0, le=1440)
    end_min: int = Field(ge=0, le=1440)
    room: str = Field(default="", max_length=64)
    created_at: AwareDatetime
    updated_at: AwareDatetime
    deleted_at: AwareDatetime | None = None


class PushRequest(BaseModel):
    habits: list[HabitRecord] = []
    logs: list[HabitLogRecord] = []
    goals: list[GoalRecord] = []
    cards: list[CardRecord] = []
    marks: list[MarkRecord] = []
    lessons: list[LessonRecord] = []


class Conflicts(BaseModel):
    """Server versions that beat the client's version under last-write-wins."""

    habits: list[HabitRecord] = []
    logs: list[HabitLogRecord] = []
    goals: list[GoalRecord] = []
    cards: list[CardRecord] = []
    marks: list[MarkRecord] = []
    lessons: list[LessonRecord] = []


class PushResponse(BaseModel):
    applied_habits: list[uuid.UUID] = []
    applied_logs: list[uuid.UUID] = []
    applied_goals: list[uuid.UUID] = []
    applied_cards: list[uuid.UUID] = []
    applied_marks: list[uuid.UUID] = []
    applied_lessons: list[uuid.UUID] = []
    conflicts: Conflicts = Conflicts()
    rejected: list[uuid.UUID] = []  # invalid: foreign id, or log whose habit is unknown


class PullResponse(BaseModel):
    habits: list[HabitRecord]
    logs: list[HabitLogRecord]
    goals: list[GoalRecord] = []
    cards: list[CardRecord] = []
    marks: list[MarkRecord] = []
    lessons: list[LessonRecord] = []
    # Cursor to send as `since` next time (max server_modified_at seen, or `since` if none).
    server_time: AwareDatetime | None
