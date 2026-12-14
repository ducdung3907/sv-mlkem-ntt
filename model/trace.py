"""Emit stage, butterfly within stage, A, B, and ROM index for ML-KEM."""
from pathlib import Path


def trace(inverse=False):
    zeta = 127 if inverse else 1
    for stage in range(7):
        length = (2 << stage) if inverse else (128 >> stage)
        butterfly = 0
        for base in range(0, 256, 2 * length):
            for a in range(base, base + length):
                yield stage, butterfly, a, a + length, zeta
                butterfly += 1
            zeta += -1 if inverse else 1


def write_traces(directory):
    directory.mkdir(parents=True, exist_ok=True)
    for name, inverse in [("ct", False), ("gs", True)]:
        with (directory / f"{name}.txt").open("w") as output:
            for row in trace(inverse):
                print(*row, file=output)


if __name__ == "__main__":
    write_traces(Path(__file__).resolve().parents[1] / "results" / "addr_gen")
