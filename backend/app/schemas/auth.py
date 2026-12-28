from marshmallow import Schema, ValidationError, fields, post_load, validate

from app.models import Role
from app.schemas.common import CleanString, PageSchema


def _password(**kwargs) -> fields.String:
    return fields.String(required=True, load_only=True, metadata={"format": "password"}, **kwargs)


def _password_rules(value: str) -> None:
    if not 12 <= len(value) <= 128:
        raise ValidationError("Must be between 12 and 128 characters.")
    if len(set(value)) < 5:
        raise ValidationError("Is too easy to guess.")


class _EmailSchema(Schema):
    email = fields.Email(required=True, validate=validate.Length(max=254))

    @post_load
    def normalise_email(self, data, **kwargs):
        data["email"] = data["email"].lower()
        return data


class RegisterSchema(_EmailSchema):
    name = CleanString(required=True, validate=validate.Length(min=1, max=100))
    password = _password(validate=_password_rules)


class LoginSchema(_EmailSchema):
    # No strength rules here: they would tell an attacker about our password policy.
    password = _password(validate=validate.Length(min=1, max=128))


class UserSchema(Schema):
    id = fields.UUID(required=True)
    email = fields.Email(required=True)
    name = fields.String(required=True)
    role = fields.Enum(Role, by_value=True, required=True)
    is_active = fields.Boolean(required=True)
    created_at = fields.AwareDateTime(required=True)


class UserPageSchema(PageSchema):
    items = fields.List(fields.Nested(UserSchema), required=True)


class UserUpdateSchema(Schema):
    role = fields.Enum(Role, by_value=True)
    is_active = fields.Boolean()


class SessionSchema(Schema):
    access_token = fields.String(required=True)
    token_type = fields.Constant("Bearer")
    expires_in = fields.Integer(required=True, metadata={"description": "Seconds"})
    user = fields.Nested(UserSchema, required=True)
