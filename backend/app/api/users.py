from flask.views import MethodView
from flask_smorest import Blueprint, abort
from sqlalchemy import select

from app.api.security import admin_required
from app.models import User
from app.schemas.auth import UserPageSchema, UserSchema, UserUpdateSchema
from app.schemas.common import PageQuerySchema
from app.services import users
from app.services.paging import get_page

blp = Blueprint(
    "users", __name__, url_prefix="/api/users", description="Accounts (administrators only)"
)


@blp.route("")
class Users(MethodView):
    @admin_required
    @blp.arguments(PageQuerySchema, location="query")
    @blp.response(200, UserPageSchema)
    def get(self, query):
        """List accounts."""
        return get_page(select(User).order_by(User.created_at, User.id), **query)


@blp.route("/<uuid:user_id>")
class UserDetail(MethodView):
    @admin_required
    @blp.arguments(UserUpdateSchema)
    @blp.response(200, UserSchema)
    @blp.alt_response(409, description="This would leave no active administrator")
    def patch(self, data, user_id):
        """Change an account's role, or activate or deactivate it."""
        try:
            user = users.update_user(user_id, data)
        except users.LastAdminError:
            abort(409, message="At least one active administrator is required.")
        if user is None:
            abort(404, message="User not found.")
        return user
