"""Entry point for the Flask command line and for gunicorn (wsgi:app)."""

from app import create_app

app = create_app()
