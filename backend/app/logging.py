"""JSON logs with a last line of defence against leaking secrets.

The code never logs request bodies, headers or query strings. The redaction below also
covers messages written by libraries and exception text.
"""

import json
import logging
import re
import sys
from datetime import UTC, datetime

from flask import Flask, g, has_request_context

REDACTED = "[REDACTED]"

_PATTERNS = (
    # user:password@host inside a URL
    (re.compile(r"(\w[\w+.-]*://[^\s:/@]*):[^\s@]+@"), rf"\1:{REDACTED}@"),
    # JSON Web Tokens
    (re.compile(r"eyJ[\w-]+\.[\w-]+\.[\w-]*"), REDACTED),
    (re.compile(r"(?i)\b(bearer|basic)\s+[\w.~+/=-]+"), rf"\1 {REDACTED}"),
    # password=..., "token": "...", refresh_token: ...
    (
        re.compile(
            r"""(?ix)
            (["']?\b[\w-]*(?:password|passwd|secret|token|authorization|cookie|api[_-]?key)["']?
            \s*[=:]\s*)
            (?:"[^"]*"|'[^']*'|[^\s,;&}\]]+)
            """
        ),
        rf"\1{REDACTED}",
    ),
)


def redact(text: str) -> str:
    for pattern, replacement in _PATTERNS:
        text = pattern.sub(replacement, text)
    return text


class JsonFormatter(logging.Formatter):
    FIELDS = ("method", "path", "status", "duration_ms", "user_id")

    def format(self, record: logging.LogRecord) -> str:
        entry = {
            "time": datetime.fromtimestamp(record.created, UTC).isoformat(timespec="milliseconds"),
            "level": record.levelname,
            "logger": record.name,
            "message": redact(record.getMessage()),
        }
        if has_request_context() and (request_id := g.get("request_id")):
            entry["request_id"] = request_id
        for name in self.FIELDS:
            if (value := getattr(record, name, None)) is not None:
                entry[name] = value
        if record.exc_info:
            entry["exception"] = redact(self.formatException(record.exc_info))
        return json.dumps(entry, default=str)


def configure_logging(app: Flask) -> None:
    handler = logging.StreamHandler(sys.stderr)
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    # Replace only our own handler, so test tools can keep theirs.
    for existing in list(root.handlers):
        if isinstance(existing.formatter, JsonFormatter):
            root.removeHandler(existing)
    root.addHandler(handler)
    root.setLevel(app.config["LOG_LEVEL"])
    # Our own access log replaces this one, which includes query strings.
    logging.getLogger("werkzeug").setLevel(logging.WARNING)
