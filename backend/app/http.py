"""Request IDs, access logs and security headers for every response."""

import logging
import re
import time
import uuid

from flask import Flask, Response, g, request

access_log = logging.getLogger("app.access")
_VALID_REQUEST_ID = re.compile(r"[A-Za-z0-9-]{8,64}")


def register_http_hooks(app: Flask) -> None:
    @app.before_request
    def start_request() -> None:
        g.started = time.perf_counter()
        supplied = request.headers.get("X-Request-ID", "")
        g.request_id = supplied if _VALID_REQUEST_ID.fullmatch(supplied) else str(uuid.uuid4())

    @app.after_request
    def finish_request(response: Response) -> Response:
        response.headers["X-Request-ID"] = g.get("request_id", "")
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Cache-Control"] = "no-store"
        if request.path not in ("/health", "/ready") or response.status_code >= 400:
            user = g.get("current_user")
            access_log.info(
                "request",
                extra={
                    "method": request.method,
                    "path": request.path,
                    "status": response.status_code,
                    "duration_ms": round(
                        (time.perf_counter() - g.get("started", time.perf_counter())) * 1000, 1
                    ),
                    "user_id": str(user.id) if user else None,
                },
            )
        return response
