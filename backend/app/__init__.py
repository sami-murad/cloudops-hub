"""CloudOps Hub API application factory."""

from flask import Flask
from werkzeug.middleware.proxy_fix import ProxyFix

from app.config import Config
from app.extensions import db, limiter, migrate, rest_api


def create_app(config: Config | None = None) -> Flask:
    config = config or Config.from_env()

    app = Flask(__name__)
    app.config.from_object(config)

    # Only trust X-Forwarded-* headers from the number of proxies we really run.
    if config.TRUSTED_PROXY_COUNT:
        hops = config.TRUSTED_PROXY_COUNT
        app.wsgi_app = ProxyFix(app.wsgi_app, x_for=hops, x_proto=hops)

    from app import models  # noqa: F401  (registers the tables for migrations)
    from app.api import register_blueprints
    from app.cli import register_commands
    from app.http import register_http_hooks
    from app.logging import configure_logging

    configure_logging(app)
    db.init_app(app)
    migrate.init_app(app, db, compare_type=True)
    limiter.init_app(app)
    rest_api.init_app(app)
    rest_api.spec.components.security_scheme(
        "bearerAuth", {"type": "http", "scheme": "bearer", "bearerFormat": "JWT"}
    )

    register_blueprints(app)
    register_http_hooks(app)
    register_commands(app)
    if config.METRICS_ENABLED:
        from app.metrics import register_metrics

        register_metrics(app)
    return app
