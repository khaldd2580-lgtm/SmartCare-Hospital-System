from datetime import timedelta

import numpy as np
from sklearn.ensemble import RandomForestRegressor


def build_features(records):
    features = []
    targets = []

    for index in range(7, len(records)):
        previous_values = [
            records[index - offset]["occupied_beds"]
            for offset in range(1, 8)
        ]

        current_date = records[index]["date"]

        features.append([
            *previous_values,
            current_date.weekday(),
            current_date.month,
        ])

        targets.append(records[index]["occupied_beds"])

    return np.array(features), np.array(targets)


def predict_next_days(records, forecast_days=7):
    if len(records) < 15:
        raise ValueError("Not enough records for forecasting.")

    X, y = build_features(records)

    if len(X) == 0:
        raise ValueError("Could not build training data.")

    model = RandomForestRegressor(
        n_estimators=200,
        random_state=42,
        max_depth=8,
    )

    model.fit(X, y)

    recent_values = [
        records[-offset]["occupied_beds"]
        for offset in range(1, 8)
    ]

    total_beds = records[-1]["total_beds"]
    last_date = records[-1]["date"]

    predictions = []

    for day in range(1, forecast_days + 1):
        target_date = last_date + timedelta(days=day)

        features = np.array([[
            *recent_values,
            target_date.weekday(),
            target_date.month,
        ]])

        predicted = float(model.predict(features)[0])
        predicted = max(0, min(total_beds, round(predicted)))

        predictions.append({
            "date": target_date.isoformat(),
            "predicted_occupied": predicted,
            "total_beds": total_beds,
            "occupancy_rate": round(
                (predicted / total_beds) * 100, 1
            ),
        })

        recent_values = [predicted] + recent_values[:6]

    return predictions