import csv
import os
from datetime import datetime, timedelta

from config import CSV_FILE


def load_occupancy_data():
    """Load daily hospital occupancy records from CSV."""

    if not os.path.exists(CSV_FILE):
        return []

    records = []

    with open(CSV_FILE, "r", encoding="utf-8-sig", newline="") as file:
        reader = csv.DictReader(file)

        for row in reader:
            try:
                date_value = datetime.strptime(
                    row["date"], "%Y-%m-%d"
                ).date()

                occupied = int(row["occupied_beds"])
                total = int(row["total_beds"])

                if total <= 0 or occupied < 0 or occupied > total:
                    continue

                records.append({
                    "date": date_value,
                    "occupied_beds": occupied,
                    "total_beds": total
                })

            except (ValueError, KeyError, TypeError):
                continue

    records.sort(key=lambda item: item["date"])

    return records


def has_enough_history(records, minimum_days=28):
    """Check whether enough recent historical data is available."""

    if len(records) < minimum_days:
        return False

    last_date = records[-1]["date"]
    today = datetime.now().date()

    return (today - last_date) <= timedelta(days=14)