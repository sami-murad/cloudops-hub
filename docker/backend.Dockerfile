# Build from the repository's main folder:
#   docker build -f docker/backend.Dockerfile -t cloudops-hub-api .

FROM python:3.14-slim AS build
ENV PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_NO_CACHE_DIR=1
RUN python -m venv /venv
COPY backend/requirements.txt /tmp/requirements.txt
RUN /venv/bin/pip install --require-hashes --only-binary=:all: -r /tmp/requirements.txt \
  && /venv/bin/pip uninstall --yes pip

FROM python:3.14-slim
ENV PATH=/venv/bin:$PATH PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 FLASK_APP=wsgi:app
# The running application never installs packages. Without pip, there is less to attack and
# nothing from pip's own bundled libraries to keep up to date.
RUN python -m pip uninstall --yes --root-user-action=ignore pip \
  && rm -r /usr/local/lib/python3.14/ensurepip \
  && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
WORKDIR /srv
COPY --from=build /venv /venv
# The files belong to root, so the running application cannot change its own code.
COPY backend/gunicorn.conf.py backend/wsgi.py ./
COPY backend/migrations ./migrations
COPY backend/app ./app
USER 10001:10001
EXPOSE 5000
HEALTHCHECK --interval=10s --timeout=3s --start-period=20s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/health', timeout=2)"]
CMD ["gunicorn", "wsgi:app"]
