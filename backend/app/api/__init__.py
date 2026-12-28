from flask import Flask

from app.extensions import rest_api


def register_blueprints(app: Flask) -> None:
    from app.api.auth import blp as auth
    from app.api.health import bp as health
    from app.api.projects import blp as projects
    from app.api.stats import blp as stats
    from app.api.tasks import blp as tasks
    from app.api.users import blp as users

    app.register_blueprint(health)
    for blueprint in (auth, users, projects, tasks, stats):
        rest_api.register_blueprint(blueprint)
