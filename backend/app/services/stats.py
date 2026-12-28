from collections.abc import Sequence

from sqlalchemy import func, select

from app.extensions import db
from app.models import Project, Task, TaskStatus, User
from app.models.mixins import utcnow
from app.services.access import projects_for


def add_task_counts(projects: Sequence[Project]) -> None:
    """Give each project a `task_counts` value, using one query for the whole list."""
    rows = db.session.execute(
        select(Task.project_id, Task.status, func.count())
        .where(Task.project_id.in_([project.id for project in projects]))
        .group_by(Task.project_id, Task.status)
    )
    counts = {(project_id, status): number for project_id, status, number in rows}
    for project in projects:
        by_status = {status.value: counts.get((project.id, status), 0) for status in TaskStatus}
        project.task_counts = {"total": sum(by_status.values()), **by_status}


def dashboard(user: User, scope: str) -> dict:
    projects = projects_for(user, scope).subquery()
    project_count = db.session.scalar(select(func.count()).select_from(projects))

    def count(*conditions):
        return func.count().filter(*conditions)

    row = db.session.execute(
        select(
            func.count().label("total"),
            count(Task.status == TaskStatus.PENDING).label("pending"),
            count(Task.status == TaskStatus.IN_PROGRESS).label("in_progress"),
            count(Task.status == TaskStatus.COMPLETED).label("completed"),
            count(Task.status != TaskStatus.COMPLETED, Task.due_date < utcnow().date()).label(
                "overdue"
            ),
        )
        .select_from(Task)
        .join(projects, projects.c.id == Task.project_id)
    ).one()

    percent = round(100 * row.completed / row.total, 1) if row.total else 0.0
    return {"projects": project_count, "tasks": row._asdict(), "completion_percent": percent}
