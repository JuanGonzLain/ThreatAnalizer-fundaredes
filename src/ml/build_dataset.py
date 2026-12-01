# Archivo: src/ml/build_dataset.py — Construye el CSV de entrenamiento a
# partir del PCAP offline. Usa src/capture.py para parsear paquetes y
# src/ml/features.py para convertir cada ventana en un vector de características.
import os
import pandas as pd
from scapy.utils import PcapReader

from src.capture import parse_packet
from src.ml.features import build_feature_vector


PCAP_PATH = "data/dataset/Monday-WorkingHours.pcap"
OUTPUT_PATH = "data/processed/training_features.csv"
TEMP_OUTPUT_PATH = f"{OUTPUT_PATH}.tmp"
ROWS_PER_WRITE = 1000


FEATURE_COLUMNS = [
    "packets_analyzed",
    "avg_payload_size",
    "avg_inter_arrival_ms",
    "protocols_detected",
    "dropped_packets",
    "tcp_count",
    "udp_count",
    "icmp_count",
    "arp_count",
    "l2_only_count",
]


def ensure_output_folder():
    # Crea la carpeta de salida si todavía no existe.
    os.makedirs("data/processed", exist_ok=True)


def initialize_output_file():
    # Inicializa el CSV temporal con las columnas esperadas por el entrenamiento.
    ensure_output_folder()
    pd.DataFrame(columns=FEATURE_COLUMNS).to_csv(TEMP_OUTPUT_PATH, index=False)


def save_feature_rows(feature_vectors):
    # Agrega al CSV temporal una colección de vectores ya calculados.
    if not feature_vectors:
        return

    row = pd.DataFrame(
        feature_vectors,
        columns=FEATURE_COLUMNS
    )

    row.to_csv(
        TEMP_OUTPUT_PATH,
        mode="a",
        header=not os.path.exists(TEMP_OUTPUT_PATH),
        index=False
    )


def build_dataset(packets_per_window=500):
    """
    Reads the PCAP in packet windows and saves each one as a row
    in data/processed/training_features.csv.

    Each row represents one network behavior sample.
    """
    if packets_per_window <= 0:
        raise ValueError("packets_per_window must be greater than zero.")
    if not os.path.isfile(PCAP_PATH):
        raise FileNotFoundError(f"PCAP dataset not found at {PCAP_PATH}.")

    initialize_output_file()

    print("Starting offline dataset generation...")
    print(f"PCAP: {PCAP_PATH}")
    print(f"Packets per window: {packets_per_window}")
    print(f"Output: {OUTPUT_PATH}")
    print("-" * 50)

    feature_rows = []
    packets = []
    packets_in_window = 0
    discarded_packets = 0
    total_packets = 0
    total_discarded = 0
    windows_processed = 0

    with PcapReader(PCAP_PATH) as reader:
        for packet in reader:
            total_packets += 1
            packets_in_window += 1
            parsed = parse_packet(packet)

            if parsed["parse_status"] == "processed":
                packets.append(parsed)
            else:
                discarded_packets += 1
                total_discarded += 1

            if packets_in_window == packets_per_window:
                feature_rows.append(
                    build_feature_vector(
                        packets,
                        {"discarded_packets": discarded_packets}
                    )
                )
                windows_processed += 1
                packets = []
                packets_in_window = 0
                discarded_packets = 0

                if len(feature_rows) >= ROWS_PER_WRITE:
                    save_feature_rows(feature_rows)
                    feature_rows = []

                if windows_processed % ROWS_PER_WRITE == 0:
                    print(
                        f"Processed {windows_processed:,} windows "
                        f"({total_packets:,} packets)..."
                    )

    if packets_in_window:
        feature_rows.append(
            build_feature_vector(
                packets,
                {"discarded_packets": discarded_packets}
            )
        )
        windows_processed += 1

    save_feature_rows(feature_rows)
    os.replace(TEMP_OUTPUT_PATH, OUTPUT_PATH)

    print("-" * 50)
    print("Dataset generation completed.")
    print(f"Packets processed: {total_packets:,}")
    print(f"Windows saved: {windows_processed:,}")
    print(f"Parser-discarded packets: {total_discarded:,}")


if __name__ == "__main__":
    build_dataset(packets_per_window=500)
