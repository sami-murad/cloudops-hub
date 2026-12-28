"""Administration commands. Run them from the backend folder, for example:

flask create-admin
flask delete-expired-tokens
"""

import click
from flask import Flask
from marshmallow import ValidationError

from app.models import Role
from app.schemas.auth import RegisterSchema
from app.services import tokens, users


def register_commands(app: Flask) -> None:
    @app.cli.command("create-admin")
    @click.option("--email", prompt="Email")
    @click.option("--name", prompt="Name")
    @click.password_option(help="Leave this out to type the password without showing it.")
    def create_admin(email: str, name: str, password: str) -> None:
        """Create an administrator account."""
        try:
            data = RegisterSchema().load({"email": email, "name": name, "password": password})
        except ValidationError as error:
            details = "; ".join(
                f"{field}: {' '.join(messages)}" for field, messages in error.messages.items()
            )
            raise click.ClickException(details) from error
        try:
            user = users.create_user(**data, role=Role.ADMIN)
        except users.EmailTakenError as error:
            raise click.ClickException("This email address is already registered.") from error
        click.echo(f"Administrator created: {user.email}")

    @app.cli.command("delete-expired-tokens")
    def delete_expired_tokens() -> None:
        """Delete refresh tokens that can no longer be used."""
        click.echo(f"Deleted {tokens.delete_expired_tokens()} expired tokens")
