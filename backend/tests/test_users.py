from concurrent.futures import ThreadPoolExecutor

from app.extensions import db
from app.models import Role
from app.services import users


def test_only_administrators_can_manage_accounts(user, client, admin):
    target = f"/api/users/{admin.user['id']}"
    assert client.get("/api/users").status_code == 401
    assert user.get("/api/users").status_code == 403
    assert user.patch(target, json={"role": "user"}).status_code == 403
    assert user.patch(f"/api/users/{user.user['id']}", json={"role": "admin"}).status_code == 403


def test_admin_lists_accounts(admin, user):
    body = admin.get("/api/users").json
    assert body["total"] == 2
    assert "password" not in str(body)


def test_role_change_works_immediately(admin, user):
    assert user.get("/api/users").status_code == 403
    response = admin.patch(f"/api/users/{user.user['id']}", json={"role": "admin"})
    assert response.json["role"] == "admin"
    assert user.get("/api/users").status_code == 200


def test_deactivation_blocks_every_kind_of_access(admin, user, client):
    admin.patch(f"/api/users/{user.user['id']}", json={"is_active": False})
    assert user.get("/api/projects").status_code == 401
    assert user.post("/api/auth/refresh").status_code == 401
    credentials = {"email": "user@example.com", "password": "correct horse battery"}
    assert client.post("/api/auth/login", json=credentials).status_code == 401


def test_last_administrator_is_protected(admin):
    target = f"/api/users/{admin.user['id']}"
    assert admin.patch(target, json={"role": "user"}).status_code == 409
    assert admin.patch(target, json={"is_active": False}).status_code == 409
    assert admin.patch(target, json={"role": "admin"}).status_code == 200


def test_two_administrators_cannot_remove_each_other_at_once(app, admin, sign_in):
    second = sign_in("second@example.com", Role.ADMIN)

    def demote(user_id):
        with app.app_context():
            try:
                users.update_user(user_id, {"role": Role.USER})
                return "changed"
            except users.LastAdminError:
                return "refused"
            finally:
                db.session.remove()

    from uuid import UUID

    with ThreadPoolExecutor(2) as pool:
        ids = [UUID(admin.user["id"]), UUID(second.user["id"])]
        assert sorted(pool.map(demote, ids)) == ["changed", "refused"]


def test_unknown_account(admin):
    missing = "/api/users/00000000-0000-0000-0000-000000000000"
    assert admin.patch(missing, json={"role": "user"}).status_code == 404


def test_create_admin_command(app, client):
    args = ["create-admin", "--email", "boss@example.com", "--name", "Boss", "--password"]
    runner = app.test_cli_runner()
    assert "password" in runner.invoke(args=[*args, "short"]).output
    result = runner.invoke(args=[*args, "a long pass phrase"])
    assert result.exit_code == 0
    assert "a long pass phrase" not in result.output
    assert "already registered" in runner.invoke(args=[*args, "a long pass phrase"]).output
    credentials = {"email": "boss@example.com", "password": "a long pass phrase"}
    assert client.post("/api/auth/login", json=credentials).json["user"]["role"] == "admin"
