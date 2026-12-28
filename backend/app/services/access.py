"""Who may see which project.

Every project and task query goes through these functions. Something the user may not see looks
exactly like something that does not exist.
"""

import uuid

from sqlalchemy import Select, select

from app.extensions import db
from app.models import Project, Task, User


def projects_for(user: User, scope: str = "own") -> Select[tuple[Project]]:
    query = select(Project)
    if scope == "all" and user.is_admin:
        return query
    return query.where(Project.owner_id == user.id)


def find_project(user: User, project_id: uuid.UUID, *, lock: bool = False) -> Project | None:
    query = projects_for(user, "all").where(Project.id == project_id)
    return db.session.scalar(query.with_for_update(read=True) if lock else query)


def find_task(user: User, task_id: uuid.UUID) -> Task | None:
    query = select(Task).join(Project, Project.id == Task.project_id).where(Task.id == task_id)
    if not user.is_admin:
        query = query.where(Project.owner_id == user.id)
    return db.session.scalar(query)
