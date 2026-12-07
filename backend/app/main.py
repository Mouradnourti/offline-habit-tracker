from fastapi import FastAPI

from app.routers import auth, sync

app = FastAPI(title="Habit Tracker Sync API", version="1.0.0")
app.include_router(auth.router)
app.include_router(sync.router)


@app.get("/health", tags=["meta"])
def health():
    return {"status": "ok"}
