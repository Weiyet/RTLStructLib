# Radix Tree pyUVM VIP

Run from the repository root using Icarus and the shared dependencies.

```sh
python3 -m pip install -r Radix_Tree/vip/pyuvm/requirements.txt
make -C Radix_Tree/vip/pyuvm SEED=123
make -C Radix_Tree/vip/pyuvm DEPTH=5 KEY_WIDTH=13 VALUE_WIDTH=17 SEED=19 SIM_BUILD=sim_build/d5
```

The default target checks both `radix_vip_active_test` and
`radix_vip_passive_test`. Set `TESTCASE` to select one. Active mode
uses the sequencer. Passive mode monitors externally driven traffic.

The scoreboard stores significant bits as strings and selects the
longest matching string for LPM. It checks the returned base, length,
value, status, occupancy and stability through response stalls.
Directed tests cover nested routes, fallback after deletion and
updates at capacity. Each mode then drives 400 seeded commands.
Use the [standalone cocotb bench](../../tb/cocotb/tb.py) to inspect
internal links and allocation.

Both modes passed with seeds 123 and 19 at depth/key bits/value bits
of 1/1/1, 3/40/65, 4/3/8, 5/13/17, 8/32/16 and 17/8/8. All 24 tests
passed XML validation.
