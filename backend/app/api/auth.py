from flask import current_app, g, jsonify, make_response, request
from flask.views import MethodView
from flask_smorest import Blueprint, abort

from app.api.security import login_required
from app.extensions import db, limiter
from app.models import User
from app.schemas.auth import LoginSchema, RegisterSchema, SessionSchema, UserSchema
from app.services import tokens, users

COOKIE_PATH = "/api/auth"

blp = Blueprint("auth", __name__, url_prefix="/api/auth", description="Sign-up and sessions")


def _session_response(user: User, refresh_token: str):
    lifetime = current_app.config["ACCESS_TOKEN_LIFETIME"]
    body = SessionSchema().dump(
        {
            "access_token": tokens.create_access_token(user),
            "expires_in": int(lifetime.total_seconds()),
            "user": user,
        }
    )
    response = make_response(jsonify(body))
    response.set_cookie(
        current_app.config["REFRESH_COOKIE_NAME"],
        refresh_token,
        max_age=current_app.config["REFRESH_TOKEN_LIFETIME"],
        path=COOKIE_PATH,
        httponly=True,  # JavaScript cannot read it
        secure=current_app.config["REFRESH_COOKIE_SECURE"],
        samesite="Strict",  # other websites cannot send it, which blocks CSRF
    )
    return response


def _refresh_cookie() -> str:
    return request.cookies.get(current_app.config["REFRESH_COOKIE_NAME"], "")


def _clear_cookie(response):
    response.delete_cookie(
        current_app.config["REFRESH_COOKIE_NAME"],
        path=COOKIE_PATH,
        httponly=True,
        secure=current_app.config["REFRESH_COOKIE_SECURE"],
        samesite="Strict",
    )
    return response


@blp.route("/register")
class Register(MethodView):
    decorators = [limiter.limit("10 per hour", methods=["POST"])]

    @blp.arguments(RegisterSchema)
    @blp.response(201, UserSchema)
    @blp.alt_response(409, description="The email address is already registered")
    def post(self, data):
        """Create an account. New accounts always have the `user` role."""
        try:
            return users.create_user(**data)
        except users.EmailTakenError:
            abort(409, message="This email address is already registered.")


@blp.route("/login")
class Login(MethodView):
    decorators = [limiter.limit("10 per minute", methods=["POST"])]

    @blp.arguments(LoginSchema)
    @blp.response(200, SessionSchema)
    @blp.alt_response(401, description="The email address or password is wrong")
    def post(self, data):
        """Sign in. Also sets the refresh token as an HttpOnly cookie."""
        user = users.authenticate(data["email"], data["password"])
        if user is None:
            abort(401, message="The email address or password is wrong.")
        refresh_token = tokens.create_refresh_token(user)
        db.session.commit()
        return _session_response(user, refresh_token)


@blp.route("/refresh")
class Refresh(MethodView):
    @blp.response(200, SessionSchema)
    @blp.alt_response(401, description="The refresh token is missing or not valid")
    def post(self):
        """Exchange the refresh cookie for a new access token. Each cookie works once."""
        try:
            user, replacement = tokens.rotate_refresh_token(_refresh_cookie())
        except tokens.InvalidTokenError:
            body = {"code": 401, "status": "Unauthorized", "message": "Sign in to continue."}
            return _clear_cookie(make_response(jsonify(body), 401))
        return _session_response(user, replacement)


@blp.route("/logout")
class Logout(MethodView):
    @blp.response(204)
    def post(self):
        """End this session and remove the refresh cookie."""
        if token := _refresh_cookie():
            tokens.end_session(token)
        return _clear_cookie(make_response("", 204))


@blp.route("/me")
class Me(MethodView):
    @login_required
    @blp.response(200, UserSchema)
    def get(self):
        """Return the signed-in user."""
        return g.current_user
