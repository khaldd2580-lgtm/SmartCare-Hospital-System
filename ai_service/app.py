from flask import Flask, jsonify
from flask_cors import CORS

from config import HOST, PORT, DEBUG, ALLOWED_ORIGINS
from services.prediction_service import get_predictions

app = Flask(__name__)

CORS(app, origins=ALLOWED_ORIGINS)


@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({
        "success": True,
        "message": "SmartCare AI Server is running"
    })


@app.route("/api/predictions", methods=["GET"])
def predictions():
    try:
        result = get_predictions()
        return jsonify(result), 200

    except Exception as error:
        app.logger.exception("Prediction error")

        return jsonify({
            "success": False,
            "message": "Could not generate predictions",
            "error": str(error)
        }), 500


if __name__ == "__main__":
    app.run(
        host=HOST,
        port=PORT,
        debug=DEBUG
    )