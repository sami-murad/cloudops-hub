"""Short-lived access tokens (JWT) and single-use refresh tokens."""

import hashlib
import secrets
import uuid

import jwt
from flask import current_app
from sqlalchemy import delete, select, update

from app.extensions import db
from app.models import RefreshToken, User
from app.models.mixins import utcnow

ALGORITHM = "HS256"
ISSUER = "cloudops-hub"
AUDIENCE = "cloudops-hub-api"


class InvalidTokenError(Exception):
    """The token is unknown, expired, revoked or already used."""


def create_access_token(user: User) -> str:
    now = utcnow()
    claims = {
        "sub": str(user.id),
        "iss": ISSUER,
        "aud": AUDIENCE,
        "iat": now,
        "exp": now + current_app.config["ACCESS_TOKEN_LIFETIME"],
    }
    return jwt.encode(claims, current_app.config["JWT_SECRET"], algorithm=ALGORITHM)


def read_access_token(token: str) -> uuid.UUID:
    try:
        claims = jwt.decode(
            token,
            current_app.config["JWT_SECRET"],
            algorithms=[ALGORITHM],
            issuer=ISSUER,
            audience=AUDIENCE,
            options={"require": ["sub", "iss", "aud", "iat", "exp"]},
        )
        return uuid.UUID(claims["sub"])
    except (jwt.InvalidTokenError, ValueError) as error:
        raise InvalidTokenError from error


def _hash(token: str) -> str:
    # The token is 256 random bits, so a fast hash is safe here. Passwords need Argon2.
    return hashlib.sha256(token.encode()).hexdigest()


def create_refresh_token(user: User, family_id: uuid.UUID | None = None) -> str:
    """Add a refresh token to the current transaction. The caller commits."""
    token = secrets.token_urlsafe(32)
    now = utcnow()
    db.session.add(
        RefreshToken(
            user_id=user.id,
            family_id=family_id or uuid.uuid4(),
            token_hash=_hash(token),
            created_at=now,
            expires_at=now + current_app.config["REFRESH_TOKEN_LIFETIME"],
        )
    )
    return token


def rotate_refresh_token(token: str) -> tuple[User, str]:
    # The row lock stops two simultaneous requests from both using the same token.
    stored = db.session.scalar(
        select(RefreshToken).where(RefreshToken.token_hash == _hash(token)).with_for_update()
    )
    if stored is None:
        raise InvalidTokenError
    if stored.revoked_at is not None:
        # An old token was used again, so somebody may have copied it. End the session.
        _revoke_family(stored.family_id)
        db.session.commit()
        raise InvalidTokenError
    user = db.session.get(User, stored.user_id)
    if stored.expires_at <= utcnow() or user is None or not user.is_active:
        raise InvalidTokenError

    stored.revoked_at = utcnow()
    replacement = create_refresh_token(user, stored.family_id)
    db.session.commit()
    return user, replacement


def end_session(token: str) -> None:
    stored = db.session.scalar(select(RefreshToken).where(RefreshToken.token_hash == _hash(token)))
    if stored is not None:
        _revoke_family(stored.family_id)
        db.session.commit()


def revoke_user_sessions(user_id: uuid.UUID) -> None:
    """End every session of one user. The caller commits."""
    db.session.execute(
        update(RefreshToken)
        .where(RefreshToken.user_id == user_id, RefreshToken.revoked_at.is_(None))
        .values(revoked_at=utcnow())
    )


def delete_expired_tokens() -> int:
    result = db.session.execute(delete(RefreshToken).where(RefreshToken.expires_at <= utcnow()))
    db.session.commit()
    return result.rowcount


def _revoke_family(family_id: uuid.UUID) -> None:
    db.session.execute(
        update(RefreshToken)
        .where(RefreshToken.family_id == family_id, RefreshToken.revoked_at.is_(None))
        .values(revoked_at=utcnow())
    )
