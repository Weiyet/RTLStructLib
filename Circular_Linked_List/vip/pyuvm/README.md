# Circular Linked List pyUVM VIP

Run from the repository root with Icarus and GNU Make.

```sh
python3 -m pip install -r Circular_Linked_List/vip/pyuvm/requirements.txt
make -C Circular_Linked_List/vip/pyuvm MAX_NODE=5 DATA_WIDTH=17 SEED=123 SIM_BUILD=sim_build/n5w17
```

Use a fresh build directory for each parameter combination. The default target
runs `cll_vip_active_test` through the sequencer and `cll_vip_passive_test`
with external pin stimulus. Select either with `TESTCASE`.

The scoreboard tracks physical addresses in logical order. It checks both
links on reads, including singleton self-links and wraparound at the head and
tail. It also checks busy, completion, faults, occupancy and read-output
clearing. Directed commands exercise slot reuse and full-pool rejection.
Two reset-separated rounds each include 150 seeded random commands.
