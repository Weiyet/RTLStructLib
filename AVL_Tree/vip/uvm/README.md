# AVL Tree SV UVM VIP

Use Verilator 5.054+ with the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `VERILATOR` and `UVM_HOME`, then run from the repository root.

```sh
make -C AVL_Tree/vip/uvm sim DEPTH=5 KEY_WIDTH=13 VALUE_WIDTH=17 JOBS=1 SIM_BUILD=sim_build/d5
make -C AVL_Tree/vip/uvm run SIM_BUILD=sim_build/d5 TEST=bst_vip_passive_test SEED=19
```

The AVL top instantiates `avl_tree` and reuses the
[BST agent and tests](../../../Binary_Search_Tree/vip/uvm/README.md).
The test names remain `bst_vip_test` and `bst_vip_passive_test`. Use a
separate build directory for each configuration. The `run` target reuses
the compiled widths.

The scoreboard predicts ordered-map results with an associative array
and checks count, response handshakes and stalls. The AVL top sets
`bus.max_cycles` to `9*DEPTH+1` to allow rotations. For external traffic,
configure the virtual `bst_vip_if` as `vif` and set `is_active=UVM_PASSIVE`.
Use the [cocotb bench](../../tb/cocotb/tb.py) for internal height checks.

Verilator 5.054 passed all eight runs across both modes, seeds 123 and
19, and two configurations (depth/key bits/value bits of 5/13/17 and
8/16/32). The scoreboard checked 3,392 transactions with zero UVM
errors or fatal reports.
