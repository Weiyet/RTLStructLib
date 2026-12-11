# FIFO pyUVM VIP

## Running

Use Linux/WSL, Icarus Verilog, GNU Make, and the pinned Python dependencies:

```sh
python3 -m pip install -r FIFO/vip/pyuvm/requirements.txt
make -C FIFO/vip/pyuvm
make -C FIFO/vip/pyuvm ASYNC=0 DEPTH=3 DATA_WIDTH=40 RD_BUFFER=0 SEED=19
```

The Makefile includes `../../../Utils/vip/pyuvm/Makefile`. Its default `check`
target runs real RTL and rejects failed, skipped, or empty cocotb XML results.
Use a clean or distinct `SIM_BUILD` when changing RTL parameters. `WAVES=1`
enables waveforms. `TB_TIMEOUT_CYCLES` bounds each test (default 100000).
`WR_PERIOD` and `RD_PERIOD` environment variables select clock periods in ns
(default 10/14, minimum 4); synchronous mode drives both ports with one clock.

`TESTCASE` selects `fifo_simple_test`, `fifo_random_test`, `fifo_reset_test`,
or `fifo_passive_test`. Without it, all four tests run actual pyUVM phases,
sequences, agents, and scoreboards; there are no timer-only placeholder tests.

## Components and integration

Import through `FIFO.vip.pyuvm` with the repository root on `PYTHONPATH`.
Create `FifoVipConfig.from_dut(dut, seed=123)`, set `fifo_vip_cfg` in
`ConfigDB`, and instantiate `FifoVipEnv`. The test entry point demonstrates
clock/reset ownership and `run_test(..., keep_singletons=True)`.

Write/read agents have separate sequencers. Set their configuration modes to
`FifoAgentMode.MONITOR_ONLY` for passive observation; passive agents create
no driver or sequencer. The standalone passive test supplies external traffic.
Each write sequence takes the config explicitly to generate full-width data.
The legacy `SLAVE` mode is unsupported and rejected.

Drivers assert enables before the sampling edge and remove them before the
next transfer. Monitors determine acceptance from pre-edge pins, sampling
registered read data after RTL updates and combinational data before the edge.
Two analysis subscribers feed an independent queue model. Reset discards the
model contents. Mismatches raise assertions, and `check_phase` requires both
verified writes and reads and a fully drained model. The standalone suite uses
both agents and enables the scoreboard; disabled scoreboards do not validate data.

## Verification

The tests cover overflow/underflow rejection, repeated fill/drain and wrap,
concurrent traffic, reset while occupied, both output modes, and passive agents.
Validated with Icarus 11.0, cocotb 1.8.1, and pyuvm 3.0.0: **64/64 tests**
passed (four scenarios, eight configurations, seeds 123/19).

| ASYNC | DEPTH | DATA_WIDTH | RD_BUFFER | Write/read clock periods (ns) |
|---:|---:|---:|---:|---|
| 0 | 1 | 1 | 0 | 10/10 |
| 0 | 1 | 8 | 1 | 10/10 |
| 0 | 3 | 40 | 0 | 10/10 |
| 0 | 5 | 17 | 1 | 10/10 |
| 1 | 2 | 8 | 0 | 10/14 |
| 1 | 4 | 8 | 1 | 14/10 |
| 1 | 8 | 40 | 0 | 10/10 |
| 1 | 16 | 8 | 1 | 10/14 |

Four negative checks also passed: no verified traffic, deliberately corrupted
RTL read data, watchdog timeout, and an unknown test selector all returned
nonzero status. Both single-entry output modes were rechecked after the final
driver response update.

Build products, logs, and regression runners remain ignored under `sim_build/`.
These simulations check digital behavior, not metastability or physical CDC timing.
