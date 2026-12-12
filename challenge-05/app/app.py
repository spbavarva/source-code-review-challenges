#!/usr/bin/env python3
"""
templater - internal service for shared report templates.

Other teams upload a YAML "report template"; the service parses it, checks that
it has the fields the dashboard needs, and saves it so reports can be rendered
later. Templates are uploaded by other employees, so the input is not trusted.

NOTE for reviewers: the bug you are looking for is in THIS file, on the import
path. web/index.html is just a front end and is not part of the review.
"""
import os
import secrets

import yaml
from flask import Flask, request, jsonify, Response

app = Flask(__name__)

TEMPLATE_DIR = os.environ.get("TEMPLATE_DIR", "/tmp/report-templates")
REQUIRED_FIELDS = ("title", "owner", "widgets")

# The templater process holds a dashboard secret in its environment, the way a
# real service holds an API key. It is never written to disk by us and no
# endpoint returns it. Reading it requires running code on the server.
FLAG = os.environ.get("FLAG") or f"FLAG{{yaml_load_runs_code_{secrets.token_hex(4)}}}"
os.environ["FLAG"] = FLAG
try:
    with open(os.environ.get("FLAG_FILE", "/tmp/templater-flag"), "w") as _fh:
        _fh.write(FLAG)  # only so the check-flag script can grade you
except OSError:
    pass


def _web_page():
    for d in (os.environ.get("WEB_DIR"), "web", "app/web", "challenge-05/app/web"):
        if d and os.path.exists(os.path.join(d, "index.html")):
            with open(os.path.join(d, "index.html")) as fh:
                return fh.read()
    return "<h1>templater</h1><p>POST YAML to /templates/import</p>"


@app.get("/")
def index():
    return Response(_web_page(), mimetype="text/html")


@app.post("/templates/import")
def import_template():
    raw = request.get_data()

    template = yaml.load(raw, Loader=yaml.Loader)

    if not isinstance(template, dict):
        return jsonify(error="template must be a YAML mapping"), 400

    missing = [f for f in REQUIRED_FIELDS if f not in template]
    if missing:
        return jsonify(error=f"missing fields: {', '.join(missing)}"), 400

    os.makedirs(TEMPLATE_DIR, exist_ok=True)
    dest = os.path.join(TEMPLATE_DIR, f"{template['title']}.yml")
    with open(dest, "w") as fh:
        yaml.safe_dump(template, fh)

    return jsonify(status="imported", fields=list(template.keys()))


@app.get("/healthz")
def healthz():
    return jsonify(status="ok")


if __name__ == "__main__":
    print("templater listening on 127.0.0.1:5000")
    app.run(host="127.0.0.1", port=5000)
