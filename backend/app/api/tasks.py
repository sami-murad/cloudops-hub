from flask import g
from flask.views import MethodView
from flask_smorest import Blueprint, abort
from sqlalchemy import select

from app.api.projects import get_project_or_404
from app.api.security import login_required
from app.extensions import db
from app.models import Task
from app.schemas.tasks import (
    TaskCreateSchema,
    TaskPageSchema,
    TaskQuerySchema,
    TaskSchema,
    TaskUpdateSchema,
)
from app.services.access import find_task
from app.services.paging import get_page

blp = Blueprint("tasks", __name__, url_prefix="/api", description="Tasks")


def get_task_or_404(task_id) -> Task:
    task = find_task(g.current_user, task_id)
    if task is None:
        abort(404, message="Task not found.")
    return task


@blp.route("/projects/<uuid:project_id>/tasks")
class ProjectTasks(MethodView):
    @login_required
    @blp.arguments(TaskQuerySchema, location="query")
    @blp.response(200, TaskPageSchema)
    def get(self, query, project_id):
        """List a project's tasks, newest first."""
        project = get_project_or_404(project_id)
        tasks = select(Task).where(Task.project_id == project.id)
        if status := query.pop("status", None):
            tasks = tasks.where(Task.status == status)
        return get_page(tasks.order_by(Task.created_at.desc(), Task.id), **query)

    @login_required
    @blp.arguments(TaskCreateSchema)
    @blp.response(201, TaskSchema)
    def post(self, data, project_id):
        """Add a task to a project."""
        # The lock stops the project from being deleted while the task is added.
        project = get_project_or_404(project_id, lock=True)
        task = Task(project_id=project.id, **data)
        db.session.add(task)
        db.session.commit()
        return task


@blp.route("/tasks/<uuid:task_id>")
class TaskDetail(MethodView):
    @login_required
    @blp.response(200, TaskSchema)
    def get(self, task_id):
        """Get one task."""
        return get_task_or_404(task_id)

    @login_required
    @blp.arguments(TaskUpdateSchema)
    @blp.response(200, TaskSchema)
    def patch(self, data, task_id):
        """Change a task."""
        task = get_task_or_404(task_id)
        for name, value in data.items():
            setattr(task, name, value)
        db.session.commit()
        return task

    @login_required
    @blp.response(204)
    def delete(self, task_id):
        """Delete a task."""
        db.session.delete(get_task_or_404(task_id))
        db.session.commit()
