import os
from pathlib import Path

import pytest
from dotenv import load_dotenv
from flask_migrate import downgrade, upgrade
from sqlalchemy import make_url, text

from app import create_app
from app.config import Config, _database_url
from app.extensions import db, limiter
from app.models import Role
from app.services import users

PASSWORD = "correct horse battery"
MIGRATIONS = str(Path(__file__).parents[1] / "migrations")


def make_config(**changes) -> Config:
    load_dotenv(Path(__file__).parents[2] / ".env")
    if raw := os.environ.get("TEST_DATABASE_URL"):
        url = make_url(raw)
    else:
        url = _database_url().set(database="cloudops_test")
    # The tests delete all rows, so they must never run against another database.
    assert url.database.endswith("_test"), "The test database name must end with _test"
    settings = {
        "ENVIRONMENT": "testing",
        "JWT_SECRET": "only-for-tests-" + "x" * 32,
        "SQLALCHEMY_DATABASE_URI": url,
        "RATELIMIT_ENABLED": False,
    }
    return Config(**(settings | changes))


@pytest.fixture(scope="session")
def app():
    app = create_app(make_config())
    app.testing = True
    with app.app_context():
        # Build the tables with the real migrations, and prove that they can be undone.
        upgrade(MIGRATIONS)
        downgrade(MIGRATIONS, "base")
        upgrade(MIGRATIONS)
    yield app
    with app.app_context():
        db.engine.dispose()


@pytest.fixture(autouse=True)
def clean_database(app):
    yield
    with app.app_context():
        db.session.rollback()
        names = ", ".join(table.name for table in db.metadata.sorted_tables)
        db.session.execute(text(f"TRUNCATE {names} CASCADE"))
        db.session.commit()


@pytest.fixture
def client(app):
    return app.test_client()


@pytest.fixture
def sign_in(app):
    """Create an account and return a client that sends its access token."""

    def _sign_in(email="user@example.com", role=Role.USER):
        with app.app_context():
            users.create_user(email=email, name="Test User", password=PASSWORD, role=role)
        client = app.test_client()
        response = client.post("/api/auth/login", json={"email": email, "password": PASSWORD})
        assert response.status_code == 200, response.json
        client.environ_base["HTTP_AUTHORIZATION"] = f"Bearer {response.json['access_token']}"
        client.user = response.json["user"]
        return client

    return _sign_in


@pytest.fixture
def user(sign_in):
    return sign_in()


@pytest.fixture
def other(sign_in):
    return sign_in("other@example.com")


@pytest.fixture
def admin(sign_in):
    return sign_in("admin@example.com", Role.ADMIN)


@pytest.fixture
def rate_limited_client():
    app = create_app(make_config(RATELIMIT_ENABLED=True))
    limiter.enabled = True
    yield app.test_client()
    with app.app_context():
        limiter.reset()
        db.engine.dispose()
    limiter.enabled = False
