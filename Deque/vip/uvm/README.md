# Deque SystemVerilog UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
From the repository root, build once per depth and width, then reuse the executable for other seeds.

```sh
make -C Deque/vip/uvm sim DEPTH=5 DATA_WIDTH=13 SEED=123 VERILATOR_FLAGS="--output-groups 16"
make -C Deque/vip/uvm run SEED=19
```

The driver applies commands on falling edges. The scoreboard samples the
selected end before the rising-edge update and models accepted operations
with an SV queue. The sequence tests both directions, idle peeks, blocked
requests, wraparound, reset while full, 1,000 random cycles and a final drain.

For passive integration, provide a virtual `deque_vip_if` as `vif` through
`uvm_config_db` and set the agent's `is_active` to `UVM_PASSIVE`.
Drive an initial reset, accept at least one operation and drain before ending.
The shared log checker requires a nonzero transaction count and rejects UVM errors.
