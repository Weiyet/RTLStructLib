# Systolic Array pyUVM VIP

From the repository root, use Icarus and the shared Python dependencies.

```sh
python3 -m pip install -r Systolic_Array/vip/pyuvm/requirements.txt
make -C Systolic_Array/vip/pyuvm SEED=123
make -C Systolic_Array/vip/pyuvm ARRAY_ROWS=2 ARRAY_COLS=3 K_DIM=3 DATA_WIDTH=4 WEIGHT_WIDTH=4 ACC_WIDTH=8 SIGNED_MATH=0 INPUT_SKEW=0 SIM_BUILD=sim_build/unsigned
```

Use a separate build directory for each parameter combination. Select
`TESTCASE=sa_vip_active_test` or `TESTCASE=sa_vip_passive_test` to run one mode.
By default both run. Passive stimulus bypasses the sequencer and driver.

The scoreboard reconstructs both matrices from sampled beats, decodes
signed lanes, computes integer dot products and masks each output to
`ACC_WIDTH`. It checks every cycle against the [top-level protocol](../../README.md#ports-and-transaction-sequence),
including repeated weights, external skew padding and stalled output rows.

Each mode aborts jobs during loading, computation and output, then completes
six jobs with operand limits, seeded random data, input gaps and stalls.
The following configurations passed both modes. Widths are activation,
weight and accumulator bits.

| Rows × columns × K | Widths | Signed | INPUT_SKEW | Seed |
|---|---|---|---|---|
| 4 × 4 × 4 | 8/8/32 | Yes | 1 | 123 |
| 1 × 1 × 1 | 8/8/32 | Yes | 1 | 19 |
| 2 × 3 × 3 | 4/4/8 | No | 0 | 123 |
| 3 × 2 × 7 | 5/3/8 | Yes | 1 | 19 |
| 4 × 2 × 2 | 8/8/32 | Yes | 0 | 123 |
