"""Health checks, configuration, logging, documentation and migrations."""

import json
import logging
from pathlib import Path

import pytest
from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from sqlalchemy import make_url

from app import create_app
from app.config import Config, ConfigError
from app.extensions import db
from app.logging import JsonFormatter, redact
from tests.conftest import make_config


def test_health_and_ready(client):
    assert client.get("/health").json == {"status": "ok"}
    assert client.get("/ready").json == {"status": "ok", "database": "ok"}


def test_database_failure_affects_ready_but_not_health():
    url = make_url("postgresql+psycopg://nobody:hidden-value@127.0.0.1:1/none_test")
    client = create_app(make_config(SQLALCHEMY_DATABASE_URI=url)).test_client()
    assert client.get("/health").status_code == 200
    response = client.get("/ready")
    assert response.status_code == 503
    assert "hidden-value" not in response.text


def test_errors_are_json_without_internal_details(client, app, monkeypatch):
    assert client.get("/missing").json["code"] == 404
    assert client.delete("/health").json["code"] == 405
    assert (
        client.post("/api/auth/login", data="{", content_type="application/json").json["code"]
        == 400
    )

    def fail(*args, **kwargs):
        raise RuntimeError("password=very-private")

    monkeypatch.setattr("app.api.auth.users.authenticate", fail)
    monkeypatch.setattr(app, "testing", False)
    monkeypatch.setitem(app.config, "PROPAGATE_EXCEPTIONS", False)
    response = client.post("/api/auth/login", json={"email": "a@example.com", "password": "x"})
    assert response.status_code == 500
    assert "very-private" not in response.text


def test_large_requests_are_refused(user):
    response = user.post("/api/projects", json={"name": "x", "description": "x" * 70_000})
    assert response.status_code == 413


def test_security_headers_and_request_id(client):
    response = client.get("/health", headers={"X-Request-ID": "abc-12345678"})
    assert response.headers["X-Request-ID"] == "abc-12345678"
    assert response.headers["X-Content-Type-Options"] == "nosniff"
    assert response.headers["Cache-Control"] == "no-store"
    unsafe = client.get("/health", headers={"X-Request-ID": "bad value"})
    assert unsafe.headers["X-Request-ID"] != "bad value"


@pytest.mark.parametrize(
    "text",
    [
        "postgresql://user:s3cr3t@host/db",
        "Authorization: Bearer s3cr3t.abc",
        'body {"password": "s3cr3t"}',
        "refresh_token=s3cr3t; path=/",
        "JWT_SECRET=s3cr3t",
        "token eyJhbGciOi.eyJzdWIi.s3cr3t",
    ],
)
def test_logs_hide_secrets(text):
    assert "s3cr3t" not in redact(text)


def test_exception_text_in_logs_is_hidden():
    try:
        raise RuntimeError("password=s3cr3t")
    except RuntimeError:
        import sys

        record = logging.LogRecord("x", logging.ERROR, "", 0, "failed", (), sys.exc_info())
    line = JsonFormatter().format(record)
    assert "s3cr3t" not in line
    assert json.loads(line)["level"] == "ERROR"


def test_requests_are_logged_without_query_strings(client, caplog):
    with caplog.at_level(logging.INFO, logger="app.access"):
        client.get("/api/projects?secret=do-not-log")
    record = caplog.records[-1]
    assert record.path == "/api/projects"
    assert "do-not-log" not in str(record.__dict__)


def test_openapi_documents_the_api(client):
    spec = client.get("/api/openapi.json").json
    for path in ("/api/auth/login", "/api/projects", "/api/tasks/{task_id}", "/api/stats"):
        assert path in spec["paths"]
    assert spec["paths"]["/api/projects"]["get"]["security"] == [{"bearerAuth": []}]
    assert "security" not in spec["paths"]["/api/auth/login"]["post"]
    assert client.get("/api/docs").status_code == 200


def test_frontend_uses_the_current_api_description(client):
    """If this fails, run `npm run api:update` in the frontend folder."""
    saved = Path(__file__).parents[2] / "frontend" / "openapi.json"
    assert json.loads(saved.read_text(encoding="utf-8")) == client.get("/api/openapi.json").json


def test_migrations_match_the_models(app):
    with app.app_context(), db.engine.connect() as connection:
        context = MigrationContext.configure(connection, opts={"compare_type": True})
        assert compare_metadata(context, db.metadata) == []


def _production_env(monkeypatch, **changes):
    monkeypatch.delenv("DATABASE_URL", raising=False)
    values = {
        "APP_ENV": "production",
        "JWT_SECRET": "z" * 40,
        "POSTGRES_USER": "app",
        "POSTGRES_PASSWORD": "p@ss/word",
        "POSTGRES_DB": "cloudops",
        "DB_HOST": "db.internal",
        "DB_PORT": "5432",
        "DB_SSLMODE": "require",
    } | changes
    for name, value in values.items():
        monkeypatch.setenv(name, value)


def test_production_configuration(monkeypatch):
    _production_env(monkeypatch)
    config = Config.from_env()
    assert config.REFRESH_COOKIE_SECURE is True
    assert config.REFRESH_COOKIE_NAME != make_config().REFRESH_COOKIE_NAME
    assert config.SQLALCHEMY_DATABASE_URI.password == "p@ss/word"
    assert config.SQLALCHEMY_DATABASE_URI.query["sslmode"] == "require"
    assert "p@ss" not in repr(config)
    assert "zzzz" not in repr(config)

    monkeypatch.setenv("DATABASE_URL", "postgresql://a:b@host/name")
    assert Config.from_env().SQLALCHEMY_DATABASE_URI.drivername == "postgresql+psycopg"


@pytest.mark.parametrize(
    "change",
    [
        {"JWT_SECRET": ""},
        {"JWT_SECRET": "short"},
        {"JWT_SECRET": "change-me-" + "x" * 40},
        {"APP_ENV": "prod"},
        {"DB_PORT": "abc"},
        {"ACCESS_TOKEN_MINUTES": "0"},
        {"POSTGRES_PASSWORD": ""},
    ],
)
def test_bad_configuration_stops_the_application(monkeypatch, change):
    _production_env(monkeypatch, **change)
    with pytest.raises(ConfigError):
        Config.from_env()
