import numpy as np


USE_LOG1P = True
STD_FLOOR = 0.1
CLIP_Z = 10.0


def _prepare(values, use_log1p):
    x = np.asarray(values, dtype=np.float64)
    if use_log1p:
        x = np.log1p(np.clip(x, 0, None))
    return x


def _as_array(scaler, key):
    value = scaler[key]
    if isinstance(value, dict):
        return np.array(
            [value[column] for column in scaler["columns"]],
            dtype=np.float64
        )
    return np.asarray(value, dtype=np.float64)


def fit_scaler(df):
    x = _prepare(df.values, USE_LOG1P)
    mean = x.mean(axis=0)
    std = np.maximum(x.std(axis=0, ddof=1), STD_FLOOR)
    return {
        "columns": list(df.columns),
        "mean": mean.tolist(),
        "std": std.tolist(),
        "log1p": USE_LOG1P,
        "std_floor": STD_FLOOR,
        "clip_z": CLIP_Z,
    }


def apply_scaler(values, scaler):
    x = _prepare(values, scaler.get("log1p", False))
    z = (x - _as_array(scaler, "mean")) / _as_array(scaler, "std")
    clip = scaler.get("clip_z")
    if clip is not None:
        z = np.clip(z, -clip, clip)
    return z
