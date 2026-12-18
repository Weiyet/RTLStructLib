# Reorder Buffer pyUVM VIP

Run with Icarus from the repository root.

```sh
python3 -m pip install -r Reorder_Buffer/vip/pyuvm/requirements.txt
make -C Reorder_Buffer/vip/pyuvm DEPTH=5 DATA_WIDTH=13 GEN_WIDTH=2 SEED=123 SIM_BUILD=sim_build/d5
```

Use separate build directories per configuration. By default the bench
runs `rob_vip_active_test` with the shared sequencer and
`rob_vip_passive_test` with external stimulus. Set `TESTCASE` to select one.

The monitor samples transfer signals at the rising edge and occupancy after
the sequential logic settles. The scoreboard keeps allocation order in a
deque and completed results in a separate dictionary. It checks the next
tag, completion errors, stalled outputs, retirement order and occupancy.

The sequence exercises stale replies after flush, 24 shuffled completion
batches with duplicate replies and randomized stalls, then 500 cycles of
mixed commands.

Both modes passed with seed 123 at depth/data/generation widths of
1/1/1, 3/65/1, 5/13/2, 8/32/4 and 17/40/3. Both detected separate
five-slot RTL faults that allowed stale or duplicate completions.
