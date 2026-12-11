# LIFO pyUVM VIP

## Run

Use Linux/WSL, Icarus Verilog, GNU Make, and the pinned dependencies:

```sh
python3 -m pip install -r LIFO/vip/pyuvm/requirements.txt
make -C LIFO/vip/pyuvm
make -C LIFO/vip/pyuvm DEPTH=3 DATA_WIDTH=17 SEED=19
```

The local Makefile includes `../../../Utils/vip/pyuvm/Makefile`. Its default
`check` target rejects failed, skipped, or empty cocotb XML results. Use a
clean or distinct `SIM_BUILD` when changing parameters. `WAVES=1` enables
waveforms. `TB_TIMEOUT_CYCLES` bounds each test (default 100000).

The four entry points are `lifo_simple_test`, `lifo_random_test`,
`lifo_reset_test`, and `lifo_passive_test`. Set `TESTCASE` to run one;
otherwise all four run. The standalone clock period is 10 ns.

## Components and integration

Import through `LIFO.vip.pyuvm`, with the repository root on `PYTHONPATH`.
Create `LifoVipConfig.from_dut(dut, seed=123)`, store it as `lifo_vip_cfg`
in `ConfigDB`, and instantiate `LifoVipEnv`. The entry point demonstrates
clock/reset ownership and `run_test(..., keep_singletons=True)`.

Set `cfg.is_active=False` for a passive agent with no driver or sequencer.
The passive test supplies external stimulus through the same pin driver helper.
Keep the scoreboard enabled for functional checking. Sequences require their
`cfg` field; `num_trans` controls push, pop, and random sequence lengths.
`LifoOp.BYPASS` represents simultaneous push/pop and preserves stored entries.

Drivers set requests at falling edges and remove them before the next transfer.
The monitor captures request pins before the rising-edge RTL updates and
results afterward. An independent stack model checks output data, held output,
full/empty flags, ignored overflow/underflow, and bypass without using driver
responses or internal RTL signals. Reset discards stored model entries.
Assertions enforce mismatches; `check_phase` rejects empty traffic or an
undrained stack.

## Verification

Directed traffic tests bypass at every occupancy, rejected full pushes and
empty pops, repeated fill/drain, and every data bit. Random tests add 500
operations across push, pop, idle, and bypass. Reset tests clear occupied
stacks and a nonzero held output, then verify recovery. Active and passive
scenarios use the same monitor and scoreboard.

Validated with Icarus 11.0, cocotb 1.8.1, and pyuvm 3.0.0: **40/40 tests**
passed (four scenarios, five configurations, seeds 123/19).

| DEPTH | DATA_WIDTH |
|---:|---:|
| 1 | 1 |
| 2 | 8 |
| 3 | 17 |
| 8 | 40 |
| 12 | 8 |

Five negative checks also passed: empty traffic, corrupted pop data, corrupted
bypass data, watchdog timeout, and an unknown test selector all returned
nonzero status.

Local runners, fault-injection RTL copies, logs, and build products remain
ignored under `sim_build/`; they are not shipped with the VIP. No RTL changes
are required by this repair.
