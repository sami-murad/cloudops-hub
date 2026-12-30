import pytest
from prometheus_client.parser import text_string_to_metric_families
from sqlalchemy.exc import OperationalError

from app import create_app
from app.extensions import db
from tests.conftest import make_config


@pytest.fixture
def metrics_client(app):
    metrics_app = create_app(make_config(METRICS_ENABLED=True))
    yield metrics_app.test_client()
    with metrics_app.app_context():
        db.engine.dispose()


def read(client):
    response = client.get("/metrics")
    assert response.status_code == 200
    families = text_string_to_metric_families(response.get_data(as_text=True))
    return {
        (sample.name, tuple(sorted(sample.labels.items()))): sample.value
        for family in families
        for sample in family.samples
    }


def requests(numbers, **labels):
    return numbers.get(("http_requests_total", tuple(sorted(labels.items()))), 0)


def test_metrics_are_off_by_default(client):
    assert client.get("/metrics").status_code == 404


def test_requests_are_counted_by_pattern_without_ids(metrics_client):
    project = "7b1d8a52-36bf-4b0e-9f0e-5a4b7f2f3a11"
    labels = {"method": "GET", "route": "/api/projects/<uuid:project_id>", "status": "401"}
    before = requests(read(metrics_client), **labels)

    metrics_client.get(f"/api/projects/{project}")

    after = read(metrics_client)
    assert requests(after, **labels) == before + 1
    assert project not in str(after)


def test_unknown_addresses_and_methods_share_one_series(metrics_client):
    before = read(metrics_client)
    for number in range(3):
        metrics_client.get(f"/scan-{number}.php")
    metrics_client.open("/api/projects", method="BREW")

    after = read(metrics_client)
    unknown = {"method": "GET", "route": "unknown", "status": "404"}
    assert requests(after, **unknown) == requests(before, **unknown) + 3
    assert not any("scan-" in str(key) or "BREW" in str(key) for key in after)


def test_health_checks_are_not_counted(metrics_client):
    metrics_client.get("/health")
    assert not any("/health" in str(key) for key in read(metrics_client))


def test_database_state(metrics_client, monkeypatch):
    assert read(metrics_client)[("cloudops_database_up", ())] == 1

    def fail(*args, **kwargs):
        raise OperationalError("SELECT 1", {}, Exception("down"))

    monkeypatch.setattr(db.session, "execute", fail)
    assert read(metrics_client)[("cloudops_database_up", ())] == 0
