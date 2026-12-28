from marshmallow import Schema, fields, validate

from app.schemas.common import CleanString, PageSchema


class ProjectCreateSchema(Schema):
    name = CleanString(required=True, validate=validate.Length(min=1, max=120))
    description = CleanString(load_default="", validate=validate.Length(max=5000))


class ProjectUpdateSchema(Schema):
    name = CleanString(validate=validate.Length(min=1, max=120))
    description = CleanString(validate=validate.Length(max=5000))


class TaskCountsSchema(Schema):
    total = fields.Integer(required=True)
    pending = fields.Integer(required=True)
    in_progress = fields.Integer(required=True)
    completed = fields.Integer(required=True)


class ProjectSchema(Schema):
    id = fields.UUID(required=True)
    owner_id = fields.UUID(required=True)
    name = fields.String(required=True)
    description = fields.String(required=True)
    task_counts = fields.Nested(TaskCountsSchema, required=True)
    created_at = fields.AwareDateTime(required=True)
    updated_at = fields.AwareDateTime(required=True)


class ProjectPageSchema(PageSchema):
    items = fields.List(fields.Nested(ProjectSchema), required=True)
