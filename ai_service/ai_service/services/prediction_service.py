from config import FORECAST_DAYS, MINIMUM_TRAINING_DAYS
from services.data_source import (
    load_occupancy_data,
    has_enough_history,
)
from services.forecasting import predict_next_days


def get_predictions():
    records = load_occupancy_data()

    if not records:
        return {
            "success": True,
            "mode": "DEMO",
            "message": "No historical data available yet.",
            "training_days": 0,
            "predictions": [],
        }

    if not has_enough_history(records, MINIMUM_TRAINING_DAYS):
        return {
            "success": True,
            "mode": "DEMO",
            "message": (
                "At least 28 recent daily records are required "
                "for AI forecasting."
            ),
            "training_days": len(records),
            "predictions": [],
        }

    predictions = predict_next_days(records, FORECAST_DAYS)

    return {
        "success": True,
        "mode": "AI",
        "message": "Forecast generated using historical occupancy data.",
        "training_days": len(records),
        "predictions": predictions,
    }