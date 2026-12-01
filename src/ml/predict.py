# Archivo: src/ml/predict.py — Ejecuta la detección de anomalías sobre una
# captura. Usa src/ml/features.py para crear características y src/ml/model.py
# para cargar el autoencoder; recibe los artefactos generados por train.py.
import os
import json
from functools import lru_cache

import numpy as np
import torch

from src.ml.model import Autoencoder
from src.ml.features import build_feature_vector
from src.ml.preprocess import apply_scaler


MODEL_PATH = "models/autoencoder.pt"
SCALER_PATH = "models/scaler.json"
THRESHOLD_PATH = "models/threshold.json"


@lru_cache(maxsize=None)
def load_json(path):
    # Lee un archivo JSON de configuración y reporta si no existe.
    if not os.path.exists(path):
        raise FileNotFoundError(f"File not found: {path}")

    with open(path, "r") as file:
        return json.load(file)


@lru_cache(maxsize=None)
def load_model(input_size=10):
    # Carga los pesos entrenados del autoencoder y lo deja en modo evaluación.
    if not os.path.exists(MODEL_PATH):
        raise FileNotFoundError(
            f"Model not found at {MODEL_PATH}. Run train.py first."
        )

    model = Autoencoder(input_size=input_size)

    model.load_state_dict(
        torch.load(MODEL_PATH, map_location=torch.device("cpu"))
    )

    model.eval()

    return model


def load_threshold():
    return load_json(THRESHOLD_PATH)


def calculate_reconstruction_error(model, normalized_feature_vector):
    x = torch.tensor(
        normalized_feature_vector,
        dtype=torch.float32
    ).unsqueeze(0)

    with torch.no_grad():
        reconstructed = model(x)
    per_feature = ((reconstructed - x) ** 2).squeeze(0).numpy()
    return float(per_feature.mean()), per_feature


def calculate_threat_score(error, threshold_data):
    quantiles = threshold_data.get("error_quantiles")
    if quantiles:
        percentile = np.interp(
            error,
            quantiles,
            np.linspace(0, 100, len(quantiles))
        )
        return round(float(percentile), 2)

    return min(
        round((error / threshold_data["threshold"]) * 100, 2),
        100
    )


def predict_anomaly(packets, capture_info=None):
    # Construye, normaliza y evalúa una captura, y devuelve el resultado de
    # clasificación junto con el error, umbral, puntuación y vector usado.
    feature_vector = build_feature_vector(
        packets,
        capture_info
    )

    scaler = load_json(SCALER_PATH)
    columns = scaler["columns"]
    if len(feature_vector) != len(columns):
        raise ValueError(
            "Feature vector length does not match scaler columns. "
            "Retrain the model with the current feature set."
        )

    normalized_feature_vector = apply_scaler(feature_vector, scaler)

    model = load_model(
        input_size=len(normalized_feature_vector)
    )

    threshold_data = load_threshold()
    threshold = threshold_data["threshold"]

    reconstruction_error, per_feature = calculate_reconstruction_error(
        model,
        normalized_feature_vector
    )

    if threshold <= 0:
        raise ValueError(
            "The trained anomaly threshold must be greater than zero."
        )

    is_anomaly = reconstruction_error > threshold
    threat_score = calculate_threat_score(reconstruction_error, threshold_data)
    error_ratio = round(reconstruction_error / threshold, 3)
    z_scores = {
        column: round(float(value), 3)
        for column, value in zip(columns, normalized_feature_vector)
    }
    total_feature_error = float(per_feature.sum())
    if total_feature_error == 0:
        feature_error_share = {column: 0.0 for column in columns}
    else:
        feature_error_share = {
            column: float(value / total_feature_error)
            for column, value in zip(columns, per_feature)
        }

    return {
        "is_anomaly": is_anomaly,
        "reconstruction_error": reconstruction_error,
        "threshold": threshold,
        "threat_score": threat_score,
        "feature_vector": feature_vector.tolist(),
        "status": "Anomaly" if is_anomaly else "Normal",
        "error_ratio": error_ratio,
        "z_scores": z_scores,
        "feature_error_share": feature_error_share,
    }
