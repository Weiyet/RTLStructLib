# Doubly Linked List pyUVM VIP

From the repository root, install the shared Python dependencies and run the
real RTL with Icarus, cocotb 1.8.1, and pyuvm 3.0.0.

```sh
python3 -m pip install -r Utils/vip/pyuvm/requirements.txt
make -C Doubly_Linked_List/vip/pyuvm MAX_NODE=5 DATA_WIDTH=17 SEED=123
```

The default target runs an active test and a passive test and checks cocotb's
XML results. Select one with `TESTCASE=dll_simple_test` or
`TESTCASE=dll_passive_test`. Use a separate `SIM_BUILD` or clean when changing
RTL parameters. The tests use directed requests and reproducible random data.

The active agent connects a sequencer to a driver. It exercises both pin
transactions and the block's existing sequence classes. In passive mode the
standalone bench supplies clocks and stimulus externally. Both modes send
observations from the DUT pins to the same scoreboard. It checks lowest-free-address allocation, node reuse, held read data, and both link directions.
A run must observe reset and verified traffic and finish with no pending command.

For integration, import `DllInterface` from `Doubly_Linked_List.vip.pyuvm.tb_dll`.
Construct it with the DUT handle and `active=False` for passive observation.
Set it as `pin_cfg` in your environment's `ConfigDB` scope before building
the block environment. The standalone driver owns the clock in active mode.

## Verified configurations

Active and passive simulations passed with `MAX_NODE=5 DATA_WIDTH=17` at seed 123 and
`MAX_NODE=1` at seed 19. Other parameters used the local Makefile defaults.
The scoreboard rejected reset-only traffic and an injected incorrect previous pointer.
