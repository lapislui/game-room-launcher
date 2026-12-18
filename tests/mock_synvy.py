"""A small stand-in for the Synvy backend API, for testing the in-game
Synvy helper offline. Same endpoints, request bodies and response shapes as
TASK_MANAGEMENT_AND_ASSIGNMENT.md describes, kept in memory.

    python tests/mock_synvy.py 8766

    GET    /health
    POST   /api/auth/register         {name, username, email, password}
    POST   /api/auth/login            {email (or username), password}
    GET    /api/tasks?filter=all&format=json
    POST   /api/tasks                 {title, due_at, priority, category, assigned_to_username}
    PATCH  /api/tasks/<id>            {is_completed} / {assigned_to_username}
    DELETE /api/tasks/<id>
    POST   /api/tasks/assign?format=json   {task, to}
    GET    /api/friends
    GET    /api/friends/search?q=
    POST   /api/friends/add           {username}
    DELETE /api/friends/<friend id>
    GET    /api/notifications?limit=20
    POST   /api/notifications/mark-read   {ids} or {} for all
Everything but /health and auth needs "Authorization: Bearer <token>".
Like the real server it stores is_completed and is_read as 0/1 and a
notification's data as a JSON string.
"""

import json
import sys
import uuid
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

USERS = {}  # id -> user (with password)
TOKENS = {}  # token -> user id
TASKS = {}  # id -> task
FRIENDS = set()  # (user id, friend id)
NOTES = []  # notifications


def now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")


def public(user: dict) -> dict:
    return {k: user[k] for k in ("id", "name", "username", "email", "timezone", "created_at")}


def find_user(handle: str):
    handle = handle.strip().lstrip("@").lower()
    for user in USERS.values():
        if handle in (user["username"].lower(), user["email"].lower(), user["name"].lower()):
            return user
    return None


def with_names(task: dict) -> dict:
    out = dict(task)
    for role, key in (("assigner", "assigned_by_user_id"), ("assignee", "assigned_to_user_id")):
        user = USERS.get(task.get(key) or "")
        out[role + "_name"] = user["name"] if user else None
        out[role + "_username"] = user["username"] if user else None
    return out


def notify(assignee_id: str, assigner_id: str, task: dict) -> None:
    if not assignee_id or assignee_id == assigner_id:
        return
    assigner = USERS[assigner_id]
    NOTES.append({
        "id": str(uuid.uuid4()), "user_id": assignee_id, "actor_id": assigner_id, "type": "task_assigned",
        "title": "\U0001F4CB New Task Assigned", "body": '@%s assigned you: "%s"' % (assigner["username"], task["title"]),
        "data": json.dumps({"taskId": task["id"], "url": "/?view=tasks&taskId=" + task["id"]}), "is_read": 0, "created_at": now(),
    })


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        print("REQ", self.command, self.path, flush=True)

    def reply(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def fail(self, code: int, error: str) -> None:
        self.reply(code, {"success": False, "error": error})

    def body(self) -> dict:
        length = int(self.headers.get("Content-Length") or 0)
        if not length:
            return {}
        try:
            return json.loads(self.rfile.read(length))
        except ValueError:
            return {}

    def me(self):
        auth = self.headers.get("Authorization", "")
        uid = TOKENS.get(auth[7:]) if auth.startswith("Bearer ") else None
        if not uid:
            self.fail(401, "Unauthorized")
        return uid

    def route(self, method: str) -> None:
        url = urlparse(self.path)
        query = {k: v[0] for k, v in parse_qs(url.query).items()}
        parts = url.path.strip("/").split("/")
        if self.headers.get("Accept") != "application/json" and query.get("format") != "json":
            return self.fail(400, "mock: the game should always ask for JSON")
        if url.path == "/health":
            return self.reply(200, {"status": "healthy", "service": "Synvy Backend API (mock)"})

        if parts[:2] == ["api", "auth"]:
            data = self.body()
            if parts[2:] == ["register"] and method == "POST":
                if not data.get("email") or not data.get("password") or not data.get("name"):
                    return self.fail(400, "Name, email and password are required")
                username = (data.get("username") or data["email"].split("@")[0]).lower()
                if find_user(username) or find_user(data["email"]):
                    return self.fail(409, "User already exists")
                user = {"id": str(uuid.uuid4()), "name": data["name"], "username": username, "email": data["email"],
                        "password": data["password"], "timezone": data.get("timezone", "UTC"), "created_at": now()}
                USERS[user["id"]] = user
                token = uuid.uuid4().hex
                TOKENS[token] = user["id"]
                return self.reply(201, {"success": True, "data": {"token": token, "user": public(user)}})
            if parts[2:] == ["login"] and method == "POST":
                user = find_user(data.get("email", ""))
                if not user or user["password"] != data.get("password"):
                    return self.fail(401, "Invalid email or password")
                token = uuid.uuid4().hex
                TOKENS[token] = user["id"]
                return self.reply(200, {"success": True, "data": {"token": token, "user": public(user)}})
            return self.fail(404, "Not found")

        uid = self.me()
        if not uid:
            return

        if parts[:2] == ["api", "tasks"]:
            if len(parts) == 2 and method == "GET":
                rows = [with_names(t) for t in TASKS.values() if uid in (t["user_id"], t["assigned_to_user_id"])]
                if query.get("filter", "") != "all":
                    rows = [t for t in rows if not t["is_completed"]]
                return self.reply(200, {"success": True, "count": len(rows), "data": rows})
            if len(parts) == 2 and method == "POST":
                data = self.body()
                if not data.get("title"):
                    return self.fail(400, "Title is required")
                assignee = find_user(data["assigned_to_username"]) if data.get("assigned_to_username") else None
                if data.get("assigned_to_username") and not assignee:
                    return self.fail(404, "No user called @%s" % data["assigned_to_username"].lstrip("@"))
                task = {"id": data.get("id") or str(uuid.uuid4()), "user_id": uid, "title": data["title"],
                        "description": data.get("description"), "due_at": data.get("due_at"),
                        "priority": data.get("priority", "medium"), "category": data.get("category", "other"),
                        "is_completed": 1 if data.get("is_completed") else 0, "recurrence_rule": None,
                        "assigned_to_user_id": assignee["id"] if assignee else None,
                        "assigned_by_user_id": uid if assignee else None, "created_at": now(), "updated_at": now()}
                TASKS[task["id"]] = task
                notify(task["assigned_to_user_id"], uid, task)
                return self.reply(201, {"success": True, "data": with_names(task)})
            if parts[2:] == ["assign"] and method == "POST":
                data = self.body()
                key = str(data.get("task", ""))
                task = TASKS.get(key) or next((t for t in TASKS.values() if key.lower() in t["title"].lower()), None)
                assignee = find_user(str(data.get("to", "")))
                if not task or uid not in (task["user_id"], task["assigned_to_user_id"]):
                    return self.fail(404, "Task not found")
                if not assignee:
                    return self.fail(404, "User not found")
                task.update(assigned_to_user_id=assignee["id"], assigned_by_user_id=uid, updated_at=now())
                notify(assignee["id"], uid, task)
                return self.reply(200, {"success": True, "message": "Assigned to @%s" % assignee["username"], "data": with_names(task)})
            if len(parts) == 3:
                task = TASKS.get(parts[2])
                if not task or uid not in (task["user_id"], task["assigned_to_user_id"]):
                    return self.fail(404, "Task not found")
                if method == "DELETE":
                    del TASKS[task["id"]]
                    return self.reply(200, {"success": True})
                if method == "PATCH":
                    data = self.body()
                    if "is_completed" in data:
                        task["is_completed"] = 1 if data["is_completed"] else 0
                    if "assigned_to_username" in data:
                        if data["assigned_to_username"]:
                            assignee = find_user(data["assigned_to_username"])
                            if not assignee:
                                return self.fail(404, "User not found")
                            task.update(assigned_to_user_id=assignee["id"], assigned_by_user_id=uid)
                            notify(assignee["id"], uid, task)
                        else:
                            task.update(assigned_to_user_id=None, assigned_by_user_id=None)
                    task["updated_at"] = now()
                    return self.reply(200, {"success": True, "data": with_names(task)})
            return self.fail(404, "Not found")

        if parts[:2] == ["api", "friends"]:
            if len(parts) == 2 and method == "GET":
                rows = [public(USERS[f]) for (u, f) in sorted(FRIENDS) if u == uid]
                return self.reply(200, {"success": True, "count": len(rows), "data": rows})
            if parts[2:] == ["search"] and method == "GET":
                q = query.get("q", "").lower()
                rows = [public(u) for u in USERS.values() if u["id"] != uid and (q in u["username"].lower() or q in u["name"].lower())]
                return self.reply(200, {"success": True, "users": rows[:10]})
            if parts[2:] == ["add"] and method == "POST":
                friend = find_user(str(self.body().get("username", "")))
                if not friend or friend["id"] == uid:
                    return self.fail(404, "User not found")
                FRIENDS.update({(uid, friend["id"]), (friend["id"], uid)})
                return self.reply(201, {"success": True, "data": public(friend)})
            if len(parts) == 3 and method == "DELETE":
                FRIENDS.discard((uid, parts[2]))
                FRIENDS.discard((parts[2], uid))
                return self.reply(200, {"success": True})
            return self.fail(404, "Not found")

        if parts[:2] == ["api", "notifications"]:
            mine = [n for n in NOTES if n["user_id"] == uid]
            if len(parts) == 2 and method == "GET":
                rows = list(reversed(mine))[: int(query.get("limit", 20))]
                return self.reply(200, {"success": True, "data": rows, "unreadCount": sum(1 for n in mine if not n["is_read"])})
            if parts[2:] == ["mark-read"] and method == "POST":
                ids = self.body().get("ids")
                for n in mine:
                    if not ids or n["id"] in ids:
                        n["is_read"] = 1
                return self.reply(200, {"success": True})
        return self.fail(404, "Not found")

    def do_GET(self):
        self.route("GET")

    def do_POST(self):
        self.route("POST")

    def do_PATCH(self):
        self.route("PATCH")

    def do_DELETE(self):
        self.route("DELETE")


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
