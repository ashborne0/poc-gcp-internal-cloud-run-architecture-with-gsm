import os

import google.auth.transport.requests
import google.oauth2.id_token
import requests
from flask import Flask

app = Flask(__name__)


@app.route("/")
def index():
    backend_url = os.environ.get("BACKEND_URL", "").rstrip("/")
    if not backend_url:
        return "<h3>BACKEND_URL is not set</h3>", 500
    # Ask the metadata server for an ID token for the backend URL.
    auth_req = google.auth.transport.requests.Request()
    id_token = google.oauth2.id_token.fetch_id_token(auth_req, backend_url)
    resp = requests.get(
        f"{backend_url}/api/data",
        headers={"Authorization": f"Bearer {id_token}"},
        timeout=10,
    )
    return f"<h3>Status: {resp.status_code}</h3><pre>{resp.text}</pre>"


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", 8080)))
