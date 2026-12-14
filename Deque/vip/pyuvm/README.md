# Deque pyUVM VIP

Install the pinned dependencies and run from the repository root.

```sh
python3 -m pip install -r Deque/vip/pyuvm/requirements.txt
make -C Deque/vip/pyuvm DEPTH=5 DATA_WIDTH=13 SEED=123 SIM_BUILD=sim_build/d5w13
```

Use a distinct build directory for each parameter combination.
The default target runs both `deque_vip_active_test` and `deque_vip_passive_test`.
Select one with `TESTCASE`. In passive mode the test drives the pins directly.

The monitor samples the selected end before each pop and after the RTL
settles. A Python deque predicts ready, occupancy flags and data for both
ends. Each run exercises blocked pushes and pops, idle peeks, wraparound,
reset while full, 1,000 seeded random cycles and a drain.
