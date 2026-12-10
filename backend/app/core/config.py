from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = "postgresql+psycopg://habit:habit@localhost:5432/habit_tracker"
    jwt_secret: str = "dev-only-secret-change-me-0123456789abcdef"
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60 * 24 * 7
    refresh_expire_days: int = 30
    reset_expire_minutes: int = 30
    # No SMTP in this project: reset tokens are logged. Set true ONLY in dev/tests
    # to also return the token in the API response.
    dev_return_reset_token: bool = False
    rate_limit_enabled: bool = True
    auth_rate_per_minute: int = 10
    sync_rate_per_minute: int = 120


def _normalize(url: str) -> str:
    """Hosts hand out postgres:// or postgresql://; SQLAlchemy needs the psycopg driver name."""
    for prefix in ("postgres://", "postgresql://"):
        if url.startswith(prefix):
            return "postgresql+psycopg://" + url[len(prefix):]
    return url


settings = Settings()
settings.database_url = _normalize(settings.database_url)
