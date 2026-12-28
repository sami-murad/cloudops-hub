from sqlalchemy import func, select

from app.extensions import db
from app.models import Task, TaskStatus, User
from app.models.mixins import utcnow
from app.services.access import projects_for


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
