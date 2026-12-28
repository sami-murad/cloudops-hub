from datetime import timedelta

import pytest

from app.models.mixins import utcnow


@pytest.fixture
def project(user):
    return user.post("/api/projects", json={"name": "Website"}).json


@pytest.fixture
def task(user, project):
    return user.post(f"/api/projects/{project['id']}/tasks", json={"title": "Write tests"}).json


def test_project_lifecycle(user, project):
    url = f"/api/projects/{project['id']}"
    assert project["owner_id"] == user.user["id"]
    assert user.get(url).json["created_at"].endswith("+00:00")
    assert user.get(url).json == project

    changed = user.patch(url, json={"name": "New name"}).json
    assert changed["name"] == "New name"
    assert changed["updated_at"] > project["updated_at"]

    assert user.delete(url).status_code == 204
    assert user.get(url).status_code == 404


def test_task_lifecycle(user, project, task):
    url = f"/api/tasks/{task['id']}"
    assert task["status"] == "pending"
    assert task["due_date"] is None
    for status in ("in_progress", "completed"):
        assert user.patch(url, json={"status": status}).json["status"] == status
    assert user.patch(url, json={"due_date": "2027-01-31"}).json["due_date"] == "2027-01-31"
    assert user.patch(url, json={"due_date": None}).json["due_date"] is None
    assert user.get(url).json["title"] == "Write tests"
    assert user.delete(url).status_code == 204
    assert user.get(url).status_code == 404


def test_projects_include_task_counts(user, other, project, task):
    user.post(f"/api/projects/{project['id']}/tasks", json={"title": "Done", "status": "completed"})
    expected = {"total": 2, "pending": 1, "in_progress": 0, "completed": 1}
    assert user.get(f"/api/projects/{project['id']}").json["task_counts"] == expected
    assert user.get("/api/projects").json["items"][0]["task_counts"] == expected
    assert other.post("/api/projects", json={"name": "Empty"}).json["task_counts"]["total"] == 0


def test_deleting_a_project_deletes_its_tasks(user, project, task):
    user.delete(f"/api/projects/{project['id']}")
    assert user.get(f"/api/tasks/{task['id']}").status_code == 404


def test_users_cannot_reach_each_others_data(other, project, task):
    project_url = f"/api/projects/{project['id']}"
    task_url = f"/api/tasks/{task['id']}"
    attempts = [
        other.get(project_url),
        other.patch(project_url, json={"name": "Mine"}),
        other.delete(project_url),
        other.get(f"{project_url}/tasks"),
        other.post(f"{project_url}/tasks", json={"title": "Mine"}),
        other.get(task_url),
        other.patch(task_url, json={"status": "completed"}),
        other.delete(task_url),
    ]
    assert [attempt.status_code for attempt in attempts] == [404] * len(attempts)
    assert other.get("/api/projects").json["total"] == 0
    assert other.get("/api/projects?scope=all").status_code == 403
    assert other.get("/api/stats?scope=all").status_code == 403


def test_everything_needs_a_signed_in_user(client, project, task):
    for url in ("/api/projects", f"/api/projects/{project['id']}", "/api/stats"):
        assert client.get(url).status_code == 401
    # Not even validation messages are shown before signing in.
    assert client.post("/api/projects", json={"wrong": 1}).status_code == 401
    assert client.delete(f"/api/tasks/{task['id']}").status_code == 401


def test_admin_can_see_and_change_all_projects(admin, project, task):
    assert admin.get("/api/projects").json["total"] == 0
    assert admin.get("/api/projects?scope=all").json["total"] == 1
    assert admin.get("/api/stats?scope=all").json["tasks"]["total"] == 1
    assert admin.get(f"/api/projects/{project['id']}").status_code == 200
    response = admin.patch(f"/api/tasks/{task['id']}", json={"status": "completed"})
    assert response.status_code == 200


@pytest.mark.parametrize(
    "body",
    [
        {},
        {"name": ""},
        {"name": "x" * 121},
        {"name": "ok", "owner_id": "00000000-0000-0000-0000-000000000000"},
        {"name": None},
        {"name": 5},
        [],
    ],
)
def test_project_validation(user, body):
    assert user.post("/api/projects", json=body).status_code == 422


@pytest.mark.parametrize(
    "body", [{"title": "x", "status": "done"}, {"title": "x", "due_date": "31/01/2027"}, {}]
)
def test_task_validation(user, project, body):
    url = f"/api/projects/{project['id']}/tasks"
    assert user.post(url, json=body).status_code == 422


def test_text_that_looks_like_sql_is_stored_as_text(user):
    name = "'); DROP TABLE users; --"
    created = user.post("/api/projects", json={"name": name}).json
    assert user.get(f"/api/projects/{created['id']}").json["name"] == name


def test_paging_and_filter(user, project):
    url = f"/api/projects/{project['id']}/tasks"
    for number in range(5):
        status = "completed" if number < 2 else "pending"
        user.post(url, json={"title": f"Task {number}", "status": status})
    first = user.get(f"{url}?page_size=2").json
    third = user.get(f"{url}?page_size=2&page=3").json
    assert [item["title"] for item in first["items"]] == ["Task 4", "Task 3"]
    assert [item["title"] for item in third["items"]] == ["Task 0"]
    assert first["total"] == 5
    assert user.get(f"{url}?status=completed").json["total"] == 2
    assert user.get(f"{url}?page_size=101").status_code == 422


def test_dashboard(user, other, project):
    empty = other.get("/api/stats").json
    assert empty["completion_percent"] == 0
    assert empty["tasks"]["total"] == 0

    yesterday = (utcnow() - timedelta(days=1)).date().isoformat()
    url = f"/api/projects/{project['id']}/tasks"
    user.post(url, json={"title": "Late", "due_date": yesterday})
    user.post(url, json={"title": "Now", "status": "in_progress"})
    user.post(url, json={"title": "Done", "status": "completed", "due_date": yesterday})
    assert user.get("/api/stats").json == {
        "projects": 1,
        "tasks": {"total": 3, "pending": 1, "in_progress": 1, "completed": 1, "overdue": 1},
        "completion_percent": 33.3,
    }
