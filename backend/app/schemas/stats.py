from marshmallow import Schema, fields, validate


class StatsQuerySchema(Schema):
    scope = fields.String(
        load_default="own",
        validate=validate.OneOf(["own", "all"]),
        metadata={"description": "`all` is for administrators only"},
    )


class TaskStatsSchema(Schema):
    total = fields.Integer(required=True)
    pending = fields.Integer(required=True)
    in_progress = fields.Integer(required=True)
    completed = fields.Integer(required=True)
    overdue = fields.Integer(
        required=True, metadata={"description": "Not completed and due before today (UTC)"}
    )


class DashboardSchema(Schema):
    projects = fields.Integer(required=True)
    tasks = fields.Nested(TaskStatsSchema, required=True)
    completion_percent = fields.Float(required=True)
