"""Run one named bench or the whole regression from the repository root."""
import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BF = ["modadd", "modsub", "modmul", "butterfly"]
CASES = {
    "modadd": ["modadd"],
    "modsub": ["modsub"],
    "div2": ["div2"],
    "basemul": ["modadd", "modsub", "modmul", "basemul"],
    "modmul": ["modmul"],
    "nonpipe": ["modmul_nonpipe"],
    "butterfly": BF,
    "zeta_rom": ["zeta_rom"],
    "coeff_ram": ["coeff_ram"],
    "addr_gen": ["addr_gen"],
    "datapath": BF + ["div2", "addr_gen", "coeff_ram", "zeta_rom"],
    "core": BF + ["div2", "addr_gen", "coeff_ram", "zeta_rom", "core"],
}


def run(name, sim, full):
    top = "tb_ntt_" + ("modmul" if name == "nonpipe" else name)
    directory = ROOT / "results" / name
    directory.mkdir(parents=True, exist_ok=True)
    generator = {"addr_gen": "trace", "datapath": "gen_vectors", "core": "gen_vectors"}.get(name)
    if generator:
        subprocess.run([sys.executable, "-B", f"model/{generator}.py"], cwd=ROOT, check=True)
    files = ["rtl/mlkem_pkg.sv", *(f"rtl/ntt_{m}.sv" for m in CASES[name]), f"tb/{top}.sv"]
    defines = ["-DNONPIPE"] if name == "nonpipe" else []
    print(f"Running {name} with {sim}", flush=True)
    if sim == "iverilog":
        image = directory / "test.vvp"
        build = ["iverilog", "-g2012", "-s", top, "-o", image]
        execute = ["vvp", image]
    else:
        build = ["verilator", "--binary", "--timing", "-j", "2", "--top-module", top,
                 "--Mdir", directory, "-Wno-TIMESCALEMOD", "-Wno-fatal"]
        execute = [directory / ("V" + top)]
    if full and name in ("modmul", "nonpipe"):
        execute.append("+full")
    subprocess.run([*build, *defines, *files], cwd=ROOT, check=True)
    subprocess.run(execute, cwd=ROOT, check=True, timeout=900)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sim", choices=["iverilog", "verilator"], default="iverilog")
    parser.add_argument("--full", action="store_true", help="also exhaust both multiplier variants")
    parser.add_argument("case", choices=["all", *CASES], nargs="?", default="all")
    args = parser.parse_args()
    for case in CASES if args.case == "all" else [args.case]:
        run(case, args.sim, args.full)
