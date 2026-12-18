# Reorder Buffer SV UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `VERILATOR` and `UVM_HOME` and run from the repository root.

```sh
make -C Reorder_Buffer/vip/uvm sim DEPTH=5 DATA_WIDTH=13 GEN_WIDTH=2 JOBS=1 SIM_BUILD=sim_build/d5
make -C Reorder_Buffer/vip/uvm run SIM_BUILD=sim_build/d5 TEST=rob_vip_passive_test SEED=19
```

Use a fresh build directory for each parameter set. The second command
reuses the compiled dimensions. The default `rob_vip_test` drives a
sequencer. The passive test drives the pins externally and checks that
the agent creates neither a driver nor a sequencer.

The scoreboard samples the rising-edge handshakes before the state update.
It tracks a queue of tickets, records the first completion for each and
checks retirement against the oldest entry. The completion marker counts
retirements. Stimulus includes reverse-order completion, full replacement,
flush, stale tags, duplicate replies and 20 batches with random stalls.

For integration, configure the agent's virtual `rob_vip_if` as `vif`
through `uvm_config_db`. Use `is_active=UVM_PASSIVE` with external stimulus.
Drive requests before the rising edge and assert reset for at least one edge.

Verilator 5.054 passed active and passive tests with seeds 123 and 19 at
depth/data/generation widths of 5/13/2 and 8/32/4. The eight simulations
checked 1,100 retirements.
