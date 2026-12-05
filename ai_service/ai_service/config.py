import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

DATA_DIR = os.path.join(BASE_DIR, "data")

CSV_FILE = os.path.join(DATA_DIR, "daily_occupancy.csv")

HOST = "0.0.0.0"
PORT = int(os.environ.get("PORT", 5000))
DEBUG = False

MINIMUM_TRAINING_DAYS = 28
FORECAST_DAYS = 7

ALLOWED_ORIGINS = [
    "http://localhost:5173",
    "http://127.0.0.1:5173",
    "http://localhost:54283",
    "http://localhost:51691",
    "https://smart-hospital-bed-monit-3cdae.web.app",
]