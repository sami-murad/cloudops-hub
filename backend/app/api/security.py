"""Decorators that protect endpoints."""

from functools import wraps

from flask import g, request
from flask_smorest import abort

from app.extensions import db
from app.models import User
from app.services import tokens


def login_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        scheme, _, token = request.headers.get("Authorization", "").partition(" ")
        if scheme.lower() != "bearer" or not token:
            abort(401, message="Sign in to continue.")
        try:
            user_id = tokens.read_access_token(token.strip())
        except tokens.InvalidTokenError:
            abort(401, message="Your session is not valid or has expired.")
        # Reading the user on every request makes role changes and deactivation immediate.
        user = db.session.get(User, user_id)
        if user is None or not user.is_active:
            abort(401, message="Your session is not valid or has expired.")
        g.current_user = user
        return view(*args, **kwargs)

    # Adds the padlock to this endpoint in the API documentation.
    wrapper._apidoc = {
        **getattr(view, "_apidoc", {}),
        "manual_doc": {"security": [{"bearerAuth": []}]},
    }
    return wrapper


def admin_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        if not g.current_user.is_admin:
            abort(403, message="Only an administrator can do this.")
        return view(*args, **kwargs)

    return login_required(wrapper)


def check_scope(scope: str) -> None:
    if scope == "all" and not g.current_user.is_admin:
        abort(403, message="Only an administrator can see all projects.")
