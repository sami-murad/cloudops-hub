from flask import g
from flask.views import MethodView
from flask_smorest import Blueprint

from app.api.security import check_scope, login_required
from app.schemas.stats import DashboardSchema, StatsQuerySchema
from app.services import stats

blp = Blueprint("stats", __name__, url_prefix="/api/stats", description="Dashboard figures")


@blp.route("")
class Stats(MethodView):
    @login_required
    @blp.arguments(StatsQuerySchema, location="query")
    @blp.response(200, DashboardSchema)
    def get(self, query):
        """Return project and task totals for the dashboard."""
        check_scope(query["scope"])
        return stats.dashboard(g.current_user, query["scope"])
