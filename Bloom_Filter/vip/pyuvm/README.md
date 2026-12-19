# Bloom Filter pyUVM VIP

Install the shared dependencies and run from the repository root with Icarus.

```sh
python3 -m pip install -r Bloom_Filter/vip/pyuvm/requirements.txt
make -C Bloom_Filter/vip/pyuvm KEY_WIDTH=13 INDEX_WIDTH=3 SEED=123 SIM_BUILD=sim_build/k13
```

Use a separate build directory for each configuration. The default target
runs `bloom_vip_active_test` through the shared sequencer and
`bloom_vip_passive_test` with external stimulus. Set `TESTCASE` to run one.

The scoreboard maintains two sets of CRC indices. Each cycle it checks
both registered outputs against the prior contents and then applies the
insertion. Reset and clear take priority over both requests.

The test sequence checks duplicate insertion and clear priority, then
runs 20 batches. Each batch inserts 24 random keys while issuing unrelated
queries and replays every inserted key in shuffled order.

Both modes passed with seed 123 at key/index widths of 1/1, 13/3,
32/6, 65/5 and 40/8. Both detected separate default-width faults
that ignored bank B on lookup or dropped writes to bank B.
