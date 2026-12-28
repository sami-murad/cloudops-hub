from marshmallow import Schema, ValidationError, fields, validate


class CleanString(fields.String):
    """Trims spaces and rejects NUL characters, which PostgreSQL cannot store."""

    def _deserialize(self, value, attr, data, **kwargs):
        text = super()._deserialize(value, attr, data, **kwargs)
        if "\x00" in text:
            raise ValidationError("Contains a character that is not allowed.")
        return text.strip()


class PageQuerySchema(Schema):
    page = fields.Integer(load_default=1, validate=validate.Range(min=1, max=10_000))
    page_size = fields.Integer(load_default=20, validate=validate.Range(min=1, max=100))


class ScopedPageQuerySchema(PageQuerySchema):
    scope = fields.String(
        load_default="own",
        validate=validate.OneOf(["own", "all"]),
        metadata={"description": "`all` is for administrators only"},
    )


class PageSchema(Schema):
    page = fields.Integer(required=True)
    page_size = fields.Integer(required=True)
    total = fields.Integer(required=True)
