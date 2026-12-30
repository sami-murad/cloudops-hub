"""Configuration read from environment variables.

The application refuses to start with a missing or weak secret, instead of falling
back to a default that could reach production.
"""

import os
from dataclasses import dataclass, field
from datetime import timedelta
from typing import Any

from sqlalchemy import URL, make_url

ENVIRONMENTS = {"development", "testing", "production"}
MINIMUM_SECRET_LENGTH = 32


class ConfigError(RuntimeError):
    """A setting is missing or invalid."""


def _required(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise ConfigError(f"Environment variable {name} is required")
    return value


def _integer(name: str, default: int, minimum: int = 0) -> int:
    raw = os.environ.get(name, str(default))
    try:
        value = int(raw)
    except ValueError as error:
        raise ConfigError(f"Environment variable {name} must be a whole number") from error
    if value < minimum:
        raise ConfigError(f"Environment variable {name} must be {minimum} or more")
    return value


def _database_url() -> URL:
    """Use DATABASE_URL, or build a URL from separate values (easier for secrets on AWS)."""
    if raw := os.environ.get("DATABASE_URL", "").strip():
        return make_url(raw).set(drivername="postgresql+psycopg")
    query = {}
    if sslmode := os.environ.get("DB_SSLMODE", "").strip():
        query["sslmode"] = sslmode
    return URL.create(
        "postgresql+psycopg",
        username=_required("POSTGRES_USER"),
        password=_required("POSTGRES_PASSWORD"),
        host=os.environ.get("DB_HOST", "127.0.0.1"),
        port=_integer("DB_PORT", 5432, 1),
        database=_required("POSTGRES_DB"),
        query=query,
    )


@dataclass
class Config:
    ENVIRONMENT: str
    JWT_SECRET: str = field(repr=False)
    SQLALCHEMY_DATABASE_URI: URL = field(repr=False)

    ACCESS_TOKEN_LIFETIME: timedelta = timedelta(minutes=15)
    REFRESH_TOKEN_LIFETIME: timedelta = timedelta(days=7)
    TRUSTED_PROXY_COUNT: int = 0
    LOG_LEVEL: str = "INFO"
    # Adds /metrics for Prometheus. Only inside a private network, never on the internet.
    METRICS_ENABLED: bool = False

    # Requests in this API are small JSON documents.
    MAX_CONTENT_LENGTH: int = 64 * 1024

    # Counted per process. Several processes each keep their own count.
    RATELIMIT_ENABLED: bool = True
    RATELIMIT_STORAGE_URI: str = "memory://"
    RATELIMIT_HEADERS_ENABLED: bool = True

    API_TITLE: str = "CloudOps Hub API"
    API_VERSION: str = "v1"
    OPENAPI_VERSION: str = "3.0.3"
    OPENAPI_URL_PREFIX: str = "/api"
    OPENAPI_JSON_PATH: str = "openapi.json"
    OPENAPI_SWAGGER_UI_PATH: str = "/docs"
    OPENAPI_SWAGGER_UI_URL: str = "https://cdn.jsdelivr.net/npm/swagger-ui-dist@5/"

    SQLALCHEMY_ENGINE_OPTIONS: dict[str, Any] = field(
        default_factory=lambda: {
            "pool_pre_ping": True,
            "pool_size": 5,
            "max_overflow": 5,
            "hide_parameters": True,  # keeps user data out of database error messages
            "connect_args": {"connect_timeout": 3, "options": "-c timezone=utc"},
        }
    )

    def __post_init__(self) -> None:
        if self.ENVIRONMENT not in ENVIRONMENTS:
            raise ConfigError(f"APP_ENV must be one of: {', '.join(sorted(ENVIRONMENTS))}")
        if len(self.JWT_SECRET) < MINIMUM_SECRET_LENGTH:
            raise ConfigError(f"JWT_SECRET must have {MINIMUM_SECRET_LENGTH} characters or more")
        if self.JWT_SECRET.startswith("change-me"):
            raise ConfigError("JWT_SECRET still has its example value")

    @property
    def REFRESH_COOKIE_SECURE(self) -> bool:  # noqa: N802  (Flask setting name)
        return self.ENVIRONMENT == "production"

    @property
    def REFRESH_COOKIE_NAME(self) -> str:  # noqa: N802  (Flask setting name)
        # Browsers share cookies between ports of localhost. Different names keep the
        # development application and the containers from replacing each other's session.
        return "refresh_token_secure" if self.REFRESH_COOKIE_SECURE else "refresh_token"

    @classmethod
    def from_env(cls) -> Config:
        return cls(
            # Production is the default, so a forgotten setting gives the strict behaviour.
            ENVIRONMENT=os.environ.get("APP_ENV", "production").strip().lower(),
            JWT_SECRET=_required("JWT_SECRET"),
            SQLALCHEMY_DATABASE_URI=_database_url(),
            ACCESS_TOKEN_LIFETIME=timedelta(minutes=_integer("ACCESS_TOKEN_MINUTES", 15, 1)),
            REFRESH_TOKEN_LIFETIME=timedelta(days=_integer("REFRESH_TOKEN_DAYS", 7, 1)),
            TRUSTED_PROXY_COUNT=_integer("TRUSTED_PROXY_COUNT", 0),
            LOG_LEVEL=os.environ.get("LOG_LEVEL", "INFO").strip().upper(),
            METRICS_ENABLED=os.environ.get("METRICS_ENABLED", "").strip().lower() == "true",
        )
