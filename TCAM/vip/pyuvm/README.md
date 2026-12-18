# TCAM pyUVM VIP

Install the shared dependencies and run with Icarus from the repository root.

```sh
python3 -m pip install -r TCAM/vip/pyuvm/requirements.txt
make -C TCAM/vip/pyuvm DEPTH=5 KEY_WIDTH=13 DATA_WIDTH=17 SEED=123 SIM_BUILD=sim_build/d5
```

Use a separate build directory per configuration. By default the shared
pin agent runs `tcam_vip_active_test` through its sequencer and
`tcam_vip_passive_test` with external stimulus. Set `TESTCASE` to run one.

The scoreboard stores each key, mask and payload in a dictionary indexed
by slot. It forces ignored bits high on both sides of the comparison and
checks the full match vector, winner, payload, flags and update error
before applying the update.

Directed tests exercise wildcard priority, mask replacement, simultaneous
lookup and invalidate, reset and invalid addresses where representable.
Each test then runs 500 randomized pairs. The second query flips every
ignored bit of the preceding write to check wildcard behavior.

Both modes passed with seed 123 at depth/key/data widths of 1/1/1,
3/4/3, 5/13/17, 16/32/64, 33/40/65 and 64/32/64. Both detected inverted
mask polarity and reversed slot priority in separate five-slot fault tests.
