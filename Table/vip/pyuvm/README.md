# Table pyUVM VIP

From the repository root, install the shared Python dependencies and run the
real RTL with Icarus, cocotb 1.8.1, and pyuvm 3.0.0.

```sh
python3 -m pip install -r Utils/vip/pyuvm/requirements.txt
make -C Table/vip/pyuvm TABLE_SIZE=5 INPUT_RATE=3 OUTPUT_RATE=2 DATA_WIDTH=17 SEED=123
```

The default target runs an active test and a passive test and checks cocotb's
XML results. Select one with `TESTCASE=table_simple_test` or
`TESTCASE=table_passive_test`. Use a separate `SIM_BUILD` or clean when changing
RTL parameters. The tests use directed requests and reproducible random data.

The active agent connects a sequencer to a driver. It exercises both pin
transactions and the block's existing sequence classes. In passive mode the
standalone bench supplies clocks and stimulus externally. Both modes send
observations from the DUT pins to the same scoreboard. It checks packed lane order, write-first forwarding, priority on colliding writes, invalid indices, and held reads.
A run must observe reset and verified traffic and finish with no pending command.

For integration, import `TableInterface` from `Table.vip.pyuvm.tb_table`.
Construct it with the DUT handle and `active=False` for passive observation.
Set it as `pin_cfg` in your environment's `ConfigDB` scope before building
the block environment. The standalone driver owns the clock in active mode.

## Verified configurations

Active and passive simulations passed with `TABLE_SIZE=5 INPUT_RATE=3 OUTPUT_RATE=2 DATA_WIDTH=17` at seed 123 and
`TABLE_SIZE=1 INPUT_RATE=1 OUTPUT_RATE=3` at seed 19. Other parameters used the local Makefile defaults.
The scoreboard rejected reset-only traffic and an injected incorrect registered read output.
