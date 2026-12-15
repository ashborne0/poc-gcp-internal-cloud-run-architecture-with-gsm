import os
from flask import Flask, jsonify

app = Flask(__name__)


@app.route("/")
@app.route("/api/data")
def api_data():
    secret_loaded = bool(os.environ.get("STORE_CONFIG_SECRET", ""))
    return jsonify({
        "service": "store-backend",
        "message": "Hello from store-backend!",
        "secret_loaded": secret_loaded,
    })


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", 8080)))
