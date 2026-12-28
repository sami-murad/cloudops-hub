"""Health checks for containers and load balancers."""

import logging

from flask import Blueprint, jsonify
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.extensions import db, limiter

bp = Blueprint("health", __name__)
limiter.exempt(bp)
log = logging.getLogger(__name__)


@bp.get("/health")
def health():
    """The process is running. Does not touch the database."""
    return jsonify(status="ok")


@bp.get("/ready")
def ready():
    """The API can serve requests, which needs the database."""
    try:
        db.session.execute(text("SELECT 1"))
    except SQLAlchemyError:
        db.session.rollback()
        log.warning("Readiness check failed: the database is not available")
        return jsonify(status="unavailable", database="error"), 503
    return jsonify(status="ok", database="ok")
