"""Alembic environment. It uses the application's database settings and logging."""

from alembic import context
from flask import current_app

from app.extensions import db


def run_migrations() -> None:
    if context.is_offline_mode():
        raise RuntimeError("Offline (--sql) migrations are not supported")

    options = current_app.extensions["migrate"].configure_args
    with db.engine.connect() as connection:
        context.configure(connection=connection, target_metadata=db.metadata, **options)
        with context.begin_transaction():
            context.run_migrations()


run_migrations()
