from marshmallow import Schema, fields, validate

from app.models import TaskStatus
from app.schemas.common import CleanString, PageQuerySchema, PageSchema


class TaskCreateSchema(Schema):
    title = CleanString(required=True, validate=validate.Length(min=1, max=200))
    description = CleanString(load_default="", validate=validate.Length(max=5000))
    status = fields.Enum(TaskStatus, by_value=True, load_default=TaskStatus.PENDING)
    due_date = fields.Date(load_default=None, allow_none=True)


class TaskUpdateSchema(Schema):
    title = CleanString(validate=validate.Length(min=1, max=200))
    description = CleanString(validate=validate.Length(max=5000))
    status = fields.Enum(TaskStatus, by_value=True)
    due_date = fields.Date(allow_none=True)


class TaskQuerySchema(PageQuerySchema):
    status = fields.Enum(TaskStatus, by_value=True)


class TaskSchema(Schema):
    id = fields.UUID(required=True)
    project_id = fields.UUID(required=True)
    title = fields.String(required=True)
    description = fields.String(required=True)
    status = fields.Enum(TaskStatus, by_value=True, required=True)
    due_date = fields.Date(required=True, allow_none=True)
    created_at = fields.AwareDateTime(required=True)
    updated_at = fields.AwareDateTime(required=True)


class TaskPageSchema(PageSchema):
    items = fields.List(fields.Nested(TaskSchema), required=True)
