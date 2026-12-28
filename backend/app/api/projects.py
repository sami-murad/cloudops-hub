from flask import g
from flask.views import MethodView
from flask_smorest import Blueprint, abort

from app.api.security import check_scope, login_required
from app.extensions import db
from app.models import Project
from app.schemas.common import ScopedPageQuerySchema
from app.schemas.projects import (
    ProjectCreateSchema,
    ProjectPageSchema,
    ProjectSchema,
    ProjectUpdateSchema,
)
from app.services.access import find_project, projects_for
from app.services.paging import get_page
from app.services.stats import add_task_counts

blp = Blueprint("projects", __name__, url_prefix="/api/projects", description="Projects")


def get_project_or_404(project_id, *, lock: bool = False) -> Project:
    project = find_project(g.current_user, project_id, lock=lock)
    if project is None:
        abort(404, message="Project not found.")
    return project


@blp.route("")
class Projects(MethodView):
    @login_required
    @blp.arguments(ScopedPageQuerySchema, location="query")
    @blp.response(200, ProjectPageSchema)
    def get(self, query):
        """List projects, newest first."""
        scope = query.pop("scope")
        check_scope(scope)
        projects = projects_for(g.current_user, scope)
        page = get_page(projects.order_by(Project.created_at.desc(), Project.id), **query)
        add_task_counts(page["items"])
        return page

    @login_required
    @blp.arguments(ProjectCreateSchema)
    @blp.response(201, ProjectSchema)
    def post(self, data):
        """Create a project."""
        project = Project(owner_id=g.current_user.id, **data)
        db.session.add(project)
        db.session.commit()
        add_task_counts([project])
        return project


@blp.route("/<uuid:project_id>")
class ProjectDetail(MethodView):
    @login_required
    @blp.response(200, ProjectSchema)
    def get(self, project_id):
        """Get one project."""
        project = get_project_or_404(project_id)
        add_task_counts([project])
        return project

    @login_required
    @blp.arguments(ProjectUpdateSchema)
    @blp.response(200, ProjectSchema)
    def patch(self, data, project_id):
        """Change a project's name or description."""
        project = get_project_or_404(project_id)
        for name, value in data.items():
            setattr(project, name, value)
        db.session.commit()
        add_task_counts([project])
        return project

    @login_required
    @blp.response(204)
    def delete(self, project_id):
        """Delete a project and all its tasks."""
        db.session.delete(get_project_or_404(project_id))
        db.session.commit()
