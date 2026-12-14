# Digital CAM SV UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `UVM_HOME` and `VERILATOR`, then run from the repository root.

```sh
make -C Digital_CAM/vip/uvm sim DEPTH=5 KEY_WIDTH=13 DATA_WIDTH=17 SIM_BUILD=sim_build/d5 VERILATOR_FLAGS="--output-groups 16"
make -C Digital_CAM/vip/uvm run SIM_BUILD=sim_build/d5 TEST=cam_vip_passive_test SEED=19
```

Use a separate build directory per parameter set. The default
`cam_vip_test` drives one request per clock through the sequencer.
`cam_vip_passive_test` applies the same stimulus externally and checks that
the agent creates neither driver nor sequencer.

The scoreboard samples commands at rising edges and compares registered
outputs 1 ns later. It counts hits in ascending slot order and selects the
first payload before applying any write or invalidation. Directed traffic
fills the CAM with duplicate keys, invalidates winners in order, overwrites
a matching entry and resets during traffic. The sequence then runs 500
random cycles. The completion count includes searches, including misses.

For integration, set the agent's `vif` to a virtual `cam_vip_if` via
`uvm_config_db`. Set `is_active` to `UVM_PASSIVE` for external stimulus.
Assert reset across a rising edge before issuing requests.

Verilator 5.054 passed active and passive tests with seeds 123 and 19 at
depth/key/payload widths of 5/13/17 and 16/32/64. The eight runs checked
2,144 searches.
