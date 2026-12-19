# Bloom Filter SV UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `VERILATOR` and `UVM_HOME`, then run from the repository root.

```sh
make -C Bloom_Filter/vip/uvm sim KEY_WIDTH=13 INDEX_WIDTH=3 JOBS=1 SIM_BUILD=sim_build/k13
make -C Bloom_Filter/vip/uvm run TEST=bloom_vip_passive_test SEED=19 SIM_BUILD=sim_build/k13
```

Use a fresh build directory for each parameter set. The second command
reuses the compiled dimensions. The default `bloom_vip_test` drives the
sequencer. The passive test drives the interface externally and checks
that the agent creates neither a driver nor a sequencer.

The scoreboard divides the padded key by the full CRC polynomial and
tracks each bank independently. It samples requests at rising edges,
computes the expected response before applying inserts and checks the
outputs 1 ns later. The completion count includes hits and misses.

Directed requests cover duplicate keys, clear and reset priority, a
two-key collision at the default dimensions and every key bit. The
sequence then drives 1,000 randomized cycles.

For integration set the agent's virtual `bloom_vip_if` as `vif` through
`uvm_config_db`. Set `is_active=UVM_PASSIVE` for external stimulus.
Drive requests before the rising edge and start with reset or clear.

Verilator 5.054 passed both modes at key/index widths of 13/3 and 32/6
with seeds 123 and 19. The eight simulations checked 4,170 queries.
