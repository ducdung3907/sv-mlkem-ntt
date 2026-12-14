"""Write the ML-KEM twiddle ROM image (vectors/zetas.mem) from the Python model.

Run from anywhere:  python model/gen_zeta_rom.py
Output: vectors/zetas.mem, 128 lines, one 12-bit value (3 hex digits) per line.
"""
from pathlib import Path

from ntt_native import bit_reverse, generate_mlkem_zetas_rom

Q = 3329
ZETA = 17  # primitive 256th root of unity mod 3329


def main() -> None:
    zetas = generate_mlkem_zetas_rom(n=256, q=Q, w=ZETA, method="barrett")

    # Independent self-check against the definition: zetas[i] = 17^BitRev7(i) mod q
    assert len(zetas) == 128
    for i, z in enumerate(zetas):
        assert 0 <= z < Q, f"zeta {i} out of range"
        assert z == pow(ZETA, bit_reverse(i, 7), Q), f"zeta {i} wrong"

    out = Path(__file__).resolve().parent.parent / "vectors" / "zetas.mem"
    out.parent.mkdir(exist_ok=True)
    out.write_text("".join(f"{z:03x}\n" for z in zetas))
    print(f"wrote {len(zetas)} zetas to {out}")
    print("first 8:", zetas[:8])


if __name__ == "__main__":
    main()