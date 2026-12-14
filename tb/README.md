# NTT regression

From the repository root, use Python 3.9+ with Icarus Verilog and vvp on PATH.

```sh
python3 scripts/test_ntt.py
python3 scripts/test_ntt.py addr_gen
python3 scripts/test_ntt.py --full --sim verilator
```

The default run exhausts add, subtract and halving. It exercises both multiplier
variants on directed and random inputs. Add `--full` for all 11,082,241 operand
pairs on each multiplier. Verilator 5 with timing support is an alternative
backend. Run `python3 scripts/test_ntt.py -h` for individual bench names.

The runner compiles the package first and selects one multiplier source at a
time because both files declare `ntt_modmul`. All commands run from the root
so the ROM can load `vectors/zetas.mem`. Generated files go to `results/<case>/`.
The first mismatch terminates the simulation with a nonzero status.

- **modmul, nonpipe, butterfly** check valid timing on every cycle, data order,
  contiguous inputs, gaps and reset. The first sampling edge counts as stage 1.
- **addr_gen** compares both streams with five-column traces from `model/trace.py`
  (stage, within-stage index, A, B, ROM index). Mode is sampled at start.
- **zeta_rom** computes powers of 17 independently. **coeff_ram** checks host
  transfers and concurrent, disjoint butterfly reads and writes in both bank
  orders. Host and butterfly transactions are mutually exclusive.
- **datapath** connects the current modules in the bench. It compares a seeded
  polynomial against `mlkem_ntt`, then checks the inverse against the original.
  GS uses two combinational modular halvings per butterfly. The generator runs
  continuously across layers. A monitor rejects reads of pending writes.
  The bench drains the last seven pipeline stages before host readback.
  This verifies the wiring assumption for the current latencies. A future
  core controller needs its own test.
