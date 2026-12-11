# Dual Edge FF pyUVM VIP

From the repository root, install the shared Python dependencies and run the
real RTL with Icarus, cocotb 1.8.1, and pyuvm 3.0.0.

```sh
python3 -m pip install -r Utils/vip/pyuvm/requirements.txt
make -C Dual_Edge_FF/vip/pyuvm DATA_WIDTH=8 RESET_VALUE=165 SEED=123
```

The default target runs an active test and a passive test and checks cocotb's
XML results. Select one with `TESTCASE=deff_simple_test` or
`TESTCASE=deff_passive_test`. Use a separate `SIM_BUILD` or clean when changing
RTL parameters. The tests use directed requests and reproducible random data.

The active agent connects a sequencer to a driver. It exercises both pin
transactions and the block's existing sequence classes. In passive mode the
standalone bench supplies clocks and stimulus externally. Both modes send
observations from the DUT pins to the same scoreboard. It checks reset value, output hold, and independently masked updates on rising and falling edges.
A run must observe reset and verified traffic and finish with no pending command.

For integration, import `DeffInterface` from `Dual_Edge_FF.vip.pyuvm.tb_deff`.
Construct it with the DUT handle and `active=False` for passive observation.
Set it as `pin_cfg` in your environment's `ConfigDB` scope before building
the block environment. The standalone driver owns the clock in active mode.

## Verified configurations

Active and passive simulations passed with `DATA_WIDTH=8 RESET_VALUE=165` at seed 123 and
`DATA_WIDTH=1 RESET_VALUE=1` at seed 19. Other parameters used the local Makefile defaults.
The scoreboard rejected reset-only traffic and an injected incorrect falling-edge output.
