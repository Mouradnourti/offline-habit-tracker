import uuid
from datetime import datetime

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app import models, schemas
from app.models import utcnow

HABIT_FIELDS = (
    "name", "description", "frequency", "color", "kind", "target", "unit", "category",
    "icon", "sort_order", "archived_at", "after_habit_id", "created_at", "updated_at", "deleted_at",
)
LOG_FIELDS = ("habit_id", "date", "completed", "note", "value", "skipped", "updated_at", "deleted_at")
GOAL_FIELDS = (
    "habit_id", "title", "unit", "target_value", "deadline", "created_at", "updated_at", "deleted_at",
)
CARD_FIELDS = (
    "deck", "front", "back", "ease", "interval_days", "reps", "lapses", "due",
    "created_at", "updated_at", "deleted_at",
)

MARK_FIELDS = (
    "subject", "title", "score", "max_score", "weight", "date",
    "created_at", "updated_at", "deleted_at",
)
LESSON_FIELDS = (
    "subject", "weekday", "start_min", "end_min", "room",
    "created_at", "updated_at", "deleted_at",
)


# ---- users ----
def get_user_by_email(db: Session, email: str) -> models.User | None:
    return db.scalar(select(models.User).where(models.User.email == email.lower()))


def get_user(db: Session, user_id: uuid.UUID) -> models.User | None:
    return db.get(models.User, user_id)


def create_user(db: Session, email: str, password_hash: str) -> models.User:
    user = models.User(email=email.lower(), password_hash=password_hash)
    db.add(user)
    db.commit()
    return user


def delete_user_and_data(db: Session, user_id: uuid.UUID) -> None:
    """Children first (goals/logs reference habits)."""
    for model in (models.Lesson, models.Mark, models.Card, models.Goal, models.HabitLog, models.Habit):
        db.execute(delete(model).where(model.user_id == user_id))
    db.execute(delete(models.User).where(models.User.id == user_id))
    db.commit()


# ---- sync ----
def _same(row, rec, fields) -> bool:
    return all(getattr(row, f) == getattr(rec, f) for f in fields)


def _apply_lww(db, model, fields, user_id, rec, result_applied, result_conflicts, schema):
    """Insert/update one record under last-write-wins on `updated_at`.

    * unknown id            -> insert
    * incoming newer        -> overwrite
    * identical content     -> counts as applied (idempotent retry of a lost response)
    * otherwise (older/tie) -> server version wins and is returned as a conflict
    """
    row = db.get(model, rec.id)
    now = utcnow()
    if row is None:
        row = model(id=rec.id, user_id=user_id, server_modified_at=now)
        for f in fields:
            setattr(row, f, getattr(rec, f))
        db.add(row)
        result_applied.append(rec.id)
        return True
    if row.user_id != user_id:
        return False  # id belongs to someone else -> rejected
    if rec.updated_at > row.updated_at:
        for f in fields:
            setattr(row, f, getattr(rec, f))
        row.server_modified_at = now
        result_applied.append(rec.id)
    elif _same(row, rec, fields):
        result_applied.append(rec.id)
    else:
        result_conflicts.append(schema.model_validate(row))
    return True


def apply_push(db: Session, user_id: uuid.UUID, req: schemas.PushRequest) -> schemas.PushResponse:
    """Apply a batch atomically. Habits first so logs can reference habits from the same batch."""
    resp = schemas.PushResponse()
    for h in req.habits:
        if not _apply_lww(db, models.Habit, HABIT_FIELDS, user_id, h,
                          resp.applied_habits, resp.conflicts.habits, schemas.HabitRecord):
            resp.rejected.append(h.id)
    db.flush()
    for log in req.logs:
        parent = db.get(models.Habit, log.habit_id)
        if parent is None or parent.user_id != user_id or not _apply_lww(
            db, models.HabitLog, LOG_FIELDS, user_id, log,
            resp.applied_logs, resp.conflicts.logs, schemas.HabitLogRecord,
        ):
            resp.rejected.append(log.id)
    db.flush()
    for goal in req.goals:
        if goal.habit_id is not None:
            parent = db.get(models.Habit, goal.habit_id)
            if parent is None or parent.user_id != user_id:
                resp.rejected.append(goal.id)
                continue
        if not _apply_lww(db, models.Goal, GOAL_FIELDS, user_id, goal,
                          resp.applied_goals, resp.conflicts.goals, schemas.GoalRecord):
            resp.rejected.append(goal.id)
    for card in req.cards:
        if not _apply_lww(db, models.Card, CARD_FIELDS, user_id, card,
                          resp.applied_cards, resp.conflicts.cards, schemas.CardRecord):
            resp.rejected.append(card.id)
    for mark in req.marks:
        if not _apply_lww(db, models.Mark, MARK_FIELDS, user_id, mark,
                          resp.applied_marks, resp.conflicts.marks, schemas.MarkRecord):
            resp.rejected.append(mark.id)
    for lesson in req.lessons:
        if lesson.end_min <= lesson.start_min or not _apply_lww(
            db, models.Lesson, LESSON_FIELDS, user_id, lesson,
            resp.applied_lessons, resp.conflicts.lessons, schemas.LessonRecord,
        ):
            resp.rejected.append(lesson.id)
    db.commit()
    return resp


def pull_changes(db: Session, user_id: uuid.UUID, since: datetime | None) -> schemas.PullResponse:
    def q(model):
        stmt = select(model).where(model.user_id == user_id)
        if since is not None:
            stmt = stmt.where(model.server_modified_at > since)
        return list(db.scalars(stmt.order_by(model.server_modified_at)))

    habits, logs, goals = q(models.Habit), q(models.HabitLog), q(models.Goal)
    cards, marks, lessons = q(models.Card), q(models.Mark), q(models.Lesson)
    stamps = [r.server_modified_at for r in habits + logs + goals + cards + marks + lessons]
    return schemas.PullResponse(
        habits=[schemas.HabitRecord.model_validate(h) for h in habits],
        logs=[schemas.HabitLogRecord.model_validate(l) for l in logs],
        goals=[schemas.GoalRecord.model_validate(g) for g in goals],
        cards=[schemas.CardRecord.model_validate(c) for c in cards],
        marks=[schemas.MarkRecord.model_validate(m) for m in marks],
        lessons=[schemas.LessonRecord.model_validate(l) for l in lessons],
        server_time=max(stamps) if stamps else since,
    )
