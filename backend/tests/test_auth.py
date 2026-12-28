from datetime import timedelta

import jwt
import pytest
from sqlalchemy import select, update

from app.extensions import db
from app.models import RefreshToken, User
from app.models.mixins import utcnow
from app.services import tokens
from tests.conftest import PASSWORD

NEW_USER = {"email": "New@Example.com", "name": "New User", "password": PASSWORD}


def login(client, email="user@example.com", password=PASSWORD):
    return client.post("/api/auth/login", json={"email": email, "password": password})


def test_register_creates_a_normal_user(client, app):
    response = client.post("/api/auth/register", json=NEW_USER)
    assert response.status_code == 201
    assert response.json["email"] == "new@example.com"
    assert response.json["role"] == "user"
    assert "password" not in response.text
    with app.app_context():
        stored = db.session.scalar(select(User))
        assert stored.password_hash.startswith("$argon2id$")
        assert PASSWORD not in stored.password_hash


def test_register_rejects_an_attempt_to_become_admin(client):
    response = client.post("/api/auth/register", json=NEW_USER | {"role": "admin"})
    assert response.status_code == 422


def test_register_rejects_a_used_email_in_any_case(client):
    assert client.post("/api/auth/register", json=NEW_USER).status_code == 201
    again = client.post("/api/auth/register", json=NEW_USER | {"email": "NEW@EXAMPLE.COM"})
    assert again.status_code == 409


@pytest.mark.parametrize(
    "change",
    [
        {"email": "not-an-email"},
        {"password": "short"},
        {"password": "aaaaaaaaaaaaaaaa"},
        {"password": "x" * 129},
        {"name": "   "},
        {"name": "bad\x00name"},
    ],
)
def test_register_validates_input(client, change):
    assert client.post("/api/auth/register", json=NEW_USER | change).status_code == 422


def test_login_returns_a_token_and_a_protected_cookie(user):
    response = login(user)
    assert response.json["token_type"] == "Bearer"
    assert response.json["expires_in"] == 900
    cookie = response.headers["Set-Cookie"]
    assert "HttpOnly" in cookie
    assert "SameSite=Strict" in cookie
    assert "Path=/api/auth" in cookie
    assert "refresh" not in response.text


def test_login_gives_the_same_answer_for_wrong_password_and_unknown_email(user, client):
    wrong = login(client, password="wrong password")
    unknown = login(client, email="nobody@example.com")
    assert wrong.status_code == unknown.status_code == 401
    assert wrong.json == unknown.json


def test_me(user, client):
    assert user.get("/api/auth/me").json["email"] == "user@example.com"
    assert client.get("/api/auth/me").status_code == 401


def _forge(app, secret=None, **changes):
    claims = {
        "sub": "00000000-0000-0000-0000-000000000000",
        "iss": tokens.ISSUER,
        "aud": tokens.AUDIENCE,
        "iat": utcnow(),
        "exp": utcnow() + timedelta(minutes=5),
    } | changes
    return jwt.encode(claims, secret or app.config["JWT_SECRET"], algorithm="HS256")


def test_bad_access_tokens_are_rejected(app, client, user):
    own_id = user.user["id"]
    bad = [
        "",
        "not-a-token",
        _forge(app, secret="another-secret-" + "y" * 32, sub=own_id),
        _forge(app, sub=own_id, exp=utcnow() - timedelta(seconds=1)),
        _forge(app, sub=own_id, aud="another-api"),
        _forge(app, sub="not-a-uuid"),
        _forge(app),
        jwt.encode({"sub": own_id}, "", algorithm="none"),
    ]
    for token in bad:
        response = client.get("/api/auth/me", headers={"Authorization": f"Bearer {token}"})
        assert response.status_code == 401
    valid = client.get(
        "/api/auth/me", headers={"Authorization": f"Bearer {_forge(app, sub=own_id)}"}
    )
    assert valid.status_code == 200


def test_refresh_replaces_the_token(user):
    first = user.get_cookie("refresh_token", path="/api/auth").value
    response = user.post("/api/auth/refresh")
    assert response.status_code == 200
    assert user.get_cookie("refresh_token", path="/api/auth").value != first


def test_reusing_an_old_refresh_token_ends_the_session(user, app):
    stolen = user.get_cookie("refresh_token", path="/api/auth").value
    assert user.post("/api/auth/refresh").status_code == 200

    thief = app.test_client()
    thief.set_cookie("refresh_token", stolen, path="/api/auth")
    assert thief.post("/api/auth/refresh").status_code == 401
    assert user.post("/api/auth/refresh").status_code == 401


def test_only_a_hash_of_the_refresh_token_is_stored(user, app):
    token = user.get_cookie("refresh_token", path="/api/auth").value
    with app.app_context():
        assert db.session.scalar(select(RefreshToken)).token_hash != token


def test_expired_refresh_token_is_rejected_and_can_be_deleted(user, app):
    with app.app_context():
        db.session.execute(update(RefreshToken).values(expires_at=utcnow() - timedelta(days=1)))
        db.session.commit()
    assert user.post("/api/auth/refresh").status_code == 401
    result = app.test_cli_runner().invoke(args=["delete-expired-tokens"])
    assert "Deleted 1 expired tokens" in result.output


def test_logout_ends_the_session(user, app):
    token = user.get_cookie("refresh_token", path="/api/auth").value
    assert user.post("/api/auth/logout").status_code == 204
    assert user.get_cookie("refresh_token", path="/api/auth") is None
    copy = app.test_client()
    copy.set_cookie("refresh_token", token, path="/api/auth")
    assert copy.post("/api/auth/refresh").status_code == 401


def test_login_attempts_are_limited(rate_limited_client):
    codes = [login(rate_limited_client).status_code for _ in range(11)]
    assert codes == [401] * 10 + [429]
    assert rate_limited_client.get("/health").status_code == 200
