"""Numbers for Prometheus: how many requests, how fast, and whether the database answers."""

import os
import time
from collections.abc import Iterator

from flask import Flask, Response, g, request
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    REGISTRY,
    CollectorRegistry,
    Counter,
    Histogram,
    generate_latest,
)
from prometheus_client.core import GaugeMetricFamily
from prometheus_client.multiprocess import MultiProcessCollector
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.extensions import db, limiter

METHODS = {"GET", "HEAD", "OPTIONS", "POST", "PUT", "PATCH", "DELETE"}
NOT_COUNTED = {"/health", "/ready", "/metrics"}

REQUESTS = Counter("http_requests_total", "Answered requests", ["method", "route", "status"])
DURATION = Histogram(
    "http_request_duration_seconds",
    "Time until the answer was ready",
    ["method", "route"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10),
)


class DatabaseCollector:
    """Asks the database at the moment when Prometheus reads the numbers."""

    def collect(self) -> Iterator[GaugeMetricFamily]:
        try:
            db.session.execute(text("SELECT 1"))
            up = 1
        except SQLAlchemyError:
            db.session.rollback()
            up = 0
        yield GaugeMetricFamily("cloudops_database_up", "1 if the database answers", value=up)


def _registry() -> CollectorRegistry:
    if not os.environ.get("PROMETHEUS_MULTIPROC_DIR"):
        return REGISTRY
    registry = CollectorRegistry()
    MultiProcessCollector(registry)
    return registry


def register_metrics(app: Flask) -> None:
    @app.after_request
    def count(response: Response) -> Response:
        # The pattern of the address, such as /api/projects/<uuid:project_id>. Real addresses
        # would create a new series for every project and would put IDs into the statistics.
        route = request.url_rule.rule if request.url_rule else "unknown"
        if route not in NOT_COUNTED:
            method = request.method if request.method in METHODS else "OTHER"
            REQUESTS.labels(method, route, response.status_code).inc()
            if "started" in g:
                DURATION.labels(method, route).observe(time.perf_counter() - g.started)
        return response

    @app.get("/metrics")
    @limiter.exempt
    def metrics() -> Response:
        output = generate_latest(_registry())
        database = CollectorRegistry()
        database.register(DatabaseCollector())
        output += generate_latest(database)
        return Response(output, content_type=CONTENT_TYPE_LATEST)
