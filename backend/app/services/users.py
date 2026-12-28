import uuid

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError

from app.extensions import db
from app.models import Role, User
from app.services import passwords, tokens


class EmailTakenError(Exception):
    pass


class LastAdminError(Exception):
    pass


def create_user(*, email: str, name: str, password: str, role: Role = Role.USER) -> User:
    user = User(
        email=email.lower(), name=name, password_hash=passwords.hash_password(password), role=role
    )
    db.session.add(user)
    try:
        # The unique constraint decides, so two requests at once cannot both succeed.
        db.session.commit()
    except IntegrityError as error:
        db.session.rollback()
        raise EmailTakenError from error
    return user


def authenticate(email: str, password: str) -> User | None:
    user = db.session.scalar(select(User).where(User.email == email.lower()))
    valid = passwords.verify_password(user.password_hash if user else None, password)
    if user is None or not valid or not user.is_active:
        return None
    if passwords.needs_rehash(user.password_hash):
        user.password_hash = passwords.hash_password(password)
    return user


def update_user(user_id: uuid.UUID, changes: dict) -> User | None:
    # Locking every active administrator stops two of them from removing each other at once.
    admins = db.session.scalars(
        select(User)
        .where(User.role == Role.ADMIN, User.is_active)
        .order_by(User.id)
        .with_for_update()
    ).all()
    user = db.session.get(User, user_id, populate_existing=True)
    if user is None:
        db.session.rollback()
        return None

    stays_admin = changes.get("role", user.role) is Role.ADMIN and changes.get(
        "is_active", user.is_active
    )
    if user in admins and len(admins) == 1 and not stays_admin:
        db.session.rollback()
        raise LastAdminError

    for name, value in changes.items():
        setattr(user, name, value)
    if not user.is_active:
        tokens.revoke_user_sessions(user.id)
    db.session.commit()
    return user
