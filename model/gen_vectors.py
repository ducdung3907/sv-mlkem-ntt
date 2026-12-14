"""Generate repeatable input and expected coefficients for the datapath bench."""
from pathlib import Path
import random

from ntt_native import mlkem_ntt, mlkem_intt


def write_vectors(directory):
    directory.mkdir(parents=True, exist_ok=True)
    rng = random.Random(3329)
    samples = [rng.randrange(3329) for _ in range(256)]
    forward = mlkem_ntt(samples, method="mod")
    if mlkem_intt(forward, method="mod", stage_div2=True) != samples:
        raise ValueError("Python reference failed round trip")
    for name, values in [("input", samples), ("forward", forward)]:
        (directory / (name + ".mem")).write_text("".join(f"{x:03x}\n" for x in values))


if __name__ == "__main__":
    write_vectors(Path(__file__).resolve().parents[1] / "results" / "datapath")
