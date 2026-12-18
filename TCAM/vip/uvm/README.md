# TCAM SystemVerilog UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `UVM_HOME` and `VERILATOR`, then run from the repository root.

```sh
make -C TCAM/vip/uvm sim DEPTH=5 KEY_WIDTH=13 DATA_WIDTH=17 SIM_BUILD=sim_build/d5 JOBS=1 VERILATOR_FLAGS="--timescale 1ns/1ps --output-groups 16"
make -C TCAM/vip/uvm run SIM_BUILD=sim_build/d5 TEST=tcam_vip_passive_test SEED=19
```

Use a separate build directory for each parameter set. The `run` target
reuses the executable and its compiled dimensions.

The default `tcam_vip_test` drives the sequencer. The passive test drives
the interface externally and checks that the agent creates neither a
driver nor a sequencer. Both exercise wildcard priority, single-bit masks,
mask replacement, invalidation, reset and 500 randomized cycles.

The scoreboard samples requests on rising edges and checks registered
outputs 1 ns later. It compares masked keys in ascending address order
before applying the update. The completion count includes hits and misses.

For integration, set the agent's `vif` to a virtual `tcam_vip_if` via
`uvm_config_db`. Use `is_active=UVM_PASSIVE` with an external driver.
Hold reset across a rising edge before traffic.

Verilator 5.054 passed both modes at depth/key/data widths of 5/13/17
and 16/32/64 with seeds 123 and 19. The eight runs checked 2,580 searches.
