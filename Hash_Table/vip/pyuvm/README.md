# Hash Table pyUVM VIP

From the repository root, install the shared Python dependencies and run the
real RTL with Icarus, cocotb 1.8.1, and pyuvm 3.0.0.

```sh
python3 -m pip install -r Utils/vip/pyuvm/requirements.txt
make -C Hash_Table/vip/pyuvm TOTAL_INDEX=3 CHAINING_SIZE=3 KEY_WIDTH=17 SEED=123
```

The default target runs an active test and a passive test and checks cocotb's
XML results. Select one with `TESTCASE=ht_simple_test` or
`TESTCASE=ht_passive_test`. Use a separate `SIM_BUILD` or clean when changing
RTL parameters. The tests use directed requests and reproducible random data.

The active agent connects a sequencer to a driver. It exercises both pin
transactions and the block's existing sequence classes. In passive mode the
standalone bench supplies clocks and stimulus externally. Both modes send
observations from the DUT pins to the same scoreboard. It checks collisions, full-chain updates, searches, deletes, invalid commands, and bucket occupancy.
A run must observe reset and verified traffic and finish with no pending command.

For integration, import `HtInterface` from `Hash_Table.vip.pyuvm.tb_ht`.
Construct it with the DUT handle and `active=False` for passive observation.
Set it as `pin_cfg` in your environment's `ConfigDB` scope before building
the block environment. The standalone driver owns the clock in active mode.

## Verified configurations

Active and passive simulations passed with `TOTAL_INDEX=3 CHAINING_SIZE=3 KEY_WIDTH=17` at seed 123 and
`TOTAL_INDEX=1 CHAINING_SIZE=1` at seed 19. Other parameters used the local Makefile defaults.
The scoreboard rejected reset-only traffic and an injected incorrect search value.
