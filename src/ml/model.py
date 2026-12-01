# Archivo: src/ml/model.py — Define la arquitectura PyTorch del autoencoder.
# Es utilizado por src/ml/train.py para entrenar y por src/ml/predict.py para
# reconstruir vectores y calcular el error de anomalía.
import torch
import torch.nn as nn


class Autoencoder(nn.Module):
    # Modelo que comprime el vector de entrada y luego intenta reconstruirlo.

    def __init__(self, input_size=10):
        # Configura las capas del codificador y del decodificador.
        super().__init__()

        self.encoder = nn.Sequential(
            nn.Linear(input_size, 6),
            nn.ReLU(),
            nn.Linear(6, 3),
            nn.ReLU()
        )

        self.decoder = nn.Sequential(
            nn.Linear(3, 6),
            nn.ReLU(),
            nn.Linear(6, input_size)
        )

    def forward(self, x):
        # Pasa un tensor por el codificador y devuelve su reconstrucción.
        encoded = self.encoder(x)
        decoded = self.decoder(encoded)
        return decoded
