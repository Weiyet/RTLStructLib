# Binary Search Tree SV UVM VIP

Use Verilator 5.054+ with the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `VERILATOR` and `UVM_HOME` and run from the repository root.

```sh
make -C Binary_Search_Tree/vip/uvm sim DEPTH=5 KEY_WIDTH=13 VALUE_WIDTH=17 JOBS=1 SIM_BUILD=sim_build/d5
make -C Binary_Search_Tree/vip/uvm run SIM_BUILD=sim_build/d5 TEST=bst_vip_passive_test SEED=19
```

Use a separate build directory for each configuration. The second command
reuses the compiled dimensions. The default `bst_vip_test` drives requests
through the sequencer. The passive test supplies the same transactions
externally and checks that no driver or sequencer was built.

The scoreboard captures accepted commands in an associative array model.
It scans for lower bounds and checks response fields, completion time,
occupancy, stalls and response handshakes. Only consumed responses count
toward the completion marker.

The sequence covers two-child deletion, full-tree updates, sorted inserts,
slot removal and 400 randomized operations. Responses stall for up to
three extra cycles. For external stimulus configure the agent's `vif` as
a virtual `bst_vip_if`, select `UVM_PASSIVE` and assert reset across a
rising edge before sending commands.

Verilator 5.054 passed both modes at depth/key/value widths of 5/13/17
and 8/16/32 with seeds 123 and 19. The eight simulations checked 3,392
responses.
