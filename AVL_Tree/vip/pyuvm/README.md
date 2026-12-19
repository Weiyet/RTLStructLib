# AVL Tree pyUVM VIP

Run from the repository root using Icarus and the shared dependencies.

```sh
python3 -m pip install -r AVL_Tree/vip/pyuvm/requirements.txt
make -C AVL_Tree/vip/pyuvm DEPTH=5 KEY_WIDTH=13 VALUE_WIDTH=17 SEED=123 SIM_BUILD=sim_build/d5
```

The default target runs `avl_vip_active_test` through the sequencer and
`avl_vip_passive_test` with external stimulus. Set `TESTCASE` to select
one. Use separate build directories when changing dimensions.

The [BST interface](../../../Binary_Search_Tree/vip/pyuvm/tb_bst.py)
provides the ready/valid monitor and dictionary scoreboard. The AVL
subclass allows `9*DEPTH+1` cycles for a response. At depths of at least
three with at least two key bits, it first drives each of the four
rotation patterns and looks up every inserted key. Shared tests then
cover deletion, lower bounds, capacity, backpressure and 400 randomized
commands. The [standalone cocotb bench](../../tb/cocotb/tb.py) also
checks internal links and stored heights.

Both modes passed with seeds 123 and 19 at depth/key bits/value bits
of 1/1/1, 3/40/65, 4/3/8, 5/13/17, 8/16/32 and 17/8/8. All 24 tests
passed XML validation.
