# Circular Linked List SV UVM VIP

Use Verilator 5.054 or newer with the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `UVM_HOME` and `VERILATOR` before building. From the repository root, run

```sh
make -C Circular_Linked_List/vip/uvm sim MAX_NODE=5 DATA_WIDTH=17 SIM_BUILD=sim_build/n5w17 VERILATOR_FLAGS="--output-groups 16"
make -C Circular_Linked_List/vip/uvm run SIM_BUILD=sim_build/n5w17 SEED=19
make -C Circular_Linked_List/vip/uvm run SIM_BUILD=sim_build/n5w17 TEST=cll_vip_passive_test
```

`MAX_NODE` and `DATA_WIDTH` default to 8. Build a separate executable for
each parameter pair. The shared `run` target reuses the selected executable.
`TB_TIMEOUT_CYCLES` defaults to 100000 and bounds the entire test.

## Scenarios

- `cll_vip_test` drives singleton reads, full-pool rejection, slot reuse,
  first-match deletion, invalid commands, reset during a request and 300
  seeded random operations. The driver changes the inputs and keeps
  `op_start` asserted through completion to exercise request latching.
- `cll_vip_passive_test` drives the interface externally. It fills the ring,
  reads every physical address and removes each head in turn.

The scoreboard samples accepted requests at rising edges and checks outputs
1 ns later. It tracks addresses in logical order, predicts the lowest free
slot and checks both circular links, fault, busy, occupancy and endpoints.
Each request must complete within one traversal plus dispatch and update
cycles. Reset cancels any pending request.

For reuse, provide a virtual `cll_vip_if` under the `vif` configuration key
and apply reset across a rising edge. Set the agent's `is_active` to
`UVM_PASSIVE` for external stimulus. Finish after at least one completion
with no request outstanding.

## Verified configurations

Verilator 5.054 passed both tests with seeds 123 and 19 at each setting.
Counts below are completed transactions per seed. Setting
`TB_TIMEOUT_CYCLES=1` produced a nonzero exit for each configuration.

| MAX_NODE | DATA_WIDTH | Active | Passive |
|---:|---:|---:|---:|
| 1 | 1 | 319 | 3 |
| 5 | 17 | 343 | 15 |
| 8 | 8 | 361 | 24 |
