# List pyUVM VIP

## Run

Use Linux/WSL, Icarus Verilog, GNU Make, and the pinned dependencies:

```sh
python3 -m pip install -r List/vip/pyuvm/requirements.txt
make -C List/vip/pyuvm
make -C List/vip/pyuvm LENGTH=5 DATA_WIDTH=17 SUM_METHOD=2 SEED=19
```

The Makefile includes `../../../Utils/vip/pyuvm/Makefile`. Default `check`
runs the real RTL and rejects failed, skipped, or empty cocotb XML results.
Use a clean or distinct `SIM_BUILD` when changing parameters. `WAVES=1`
enables waveforms. `TB_TIMEOUT_CYCLES` bounds each command (default 1000);
the whole test is additionally bounded to that value times 1000 ns.
The standalone clock period is 10 ns.

Select `list_simple_test`, `list_random_test`, `list_reset_test`, or
`list_passive_test` with `TESTCASE`; otherwise all four run.

## Components and integration

Import through `List.vip.pyuvm` with the repository root on `PYTHONPATH`.
Create `ListVipConfig.from_dut(dut, seed=123)`, store it as `list_vip_cfg`
in `ConfigDB`, and instantiate `ListVipEnv`. The entry point demonstrates
clock/reset ownership and `run_test(..., keep_singletons=True)`.

`cfg.is_active=False` creates a passive monitor without a driver or sequencer.
Keep the scoreboard enabled for functional checking. The passive test supplies
external requests through the pin-driving helper. Existing insert, delete,
read, find, sort, and sum sequence classes remain available; configure their
`cfg` field or provide the config through `ConfigDB`.

Sequence items carry `op`, `index`, and `data`. `disturb=True` exercises busy
input changes and ignored requests. `abort=True` resets after a multicycle
command starts; it must not be used for an immediate-completion command.
Drivers collect streamed matches separately from the final response and wait
for completion to clear before sending another request.

## Checking

The monitor captures requests before RTL updates and results afterward.
The scoreboard independently tracks accepted commands and an ordered Python
list. It checks every find-all index in order, missing/extra matches, first
match, unsigned sums, indexed reads, error status, and length. Sort results
are checked by reading all indices after sorting. Busy requests must not
create another command. Reset clears storage and aborts pending work.

Assertions fail mismatches; `check_phase` rejects empty traffic, unfinished
commands, and inconsistent accepted/completed/aborted counts. The tests cover
empty/full boundaries, duplicates, consecutive search matches, full-width
sum carry, both sort directions, all helper sequences, 250 seeded random
operations, and recovery after reset during searches.

All 72 real-RTL tests passed. The validation matrix uses Icarus 11.0, cocotb 1.8.1, and pyuvm 3.0.0,
with seeds 123/19 and all four scenarios for each combination below:

| LENGTH | DATA_WIDTH | SUM_METHOD |
|---:|---:|---|
| 1 | 1 | 0, 1, 2 |
| 5 | 17 | 0, 1, 2 |
| 8 | 8 | 0, 1, 2 |

Six negative checks passed: empty traffic, watchdog timeout, an unknown test
selector, corrupted read data, corrupted sums, and corrupted find-all indices
all returned nonzero status for the expected reason.

Local runners, fault-injection RTL copies, logs, and build products remain
ignored under `sim_build/`. This repair changes verification code only.
