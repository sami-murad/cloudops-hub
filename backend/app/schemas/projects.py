from marshmallow import Schema, fields, validate

from app.schemas.common import CleanString, PageSchema


class ProjectCreateSchema(Schema):
    name = CleanString(required=True, validate=validate.Length(min=1, max=120))
    description = CleanString(load_default="", validate=validate.Length(max=5000))


class ProjectUpdateSchema(Schema):
    name = CleanString(validate=validate.Length(min=1, max=120))
    description = CleanString(validate=validate.Length(max=5000))


class ProjectSchema(Schema):
    id = fields.UUID(required=True)
    owner_id = fields.UUID(required=True)
    name = fields.String(required=True)
    description = fields.String(required=True)
    created_at = fields.AwareDateTime(required=True)
    updated_at = fields.AwareDateTime(required=True)


class ProjectPageSchema(PageSchema):
    items = fields.List(fields.Nested(ProjectSchema), required=True)
