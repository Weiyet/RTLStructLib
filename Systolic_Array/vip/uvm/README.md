# Systolic Array SV UVM VIP

Use Verilator 5.054+ with the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `VERILATOR` and `UVM_HOME`, then run from the repository root.

```sh
make -C Systolic_Array/vip/uvm sim SEED=123 VERILATOR_FLAGS="--output-groups 16"
make -C Systolic_Array/vip/uvm run TEST=sa_vip_passive_test SEED=19
```

The Makefile accepts all eight [RTL parameters](../../README.md#parameters).
Recompile for each parameter combination using a distinct `SIM_BUILD`.
Use `run` with the same directory to change the test or seed.

The active test `sa_vip_test` sends a sequence item per clock. In
`sa_vip_passive_test`, the sequence drives pins externally and the agent
only observes them. Both tests abort jobs during weight loading, computation
and stalled output, then run six matrices with extreme and random operands,
input gaps and downstream stalls.

The scoreboard accumulates each activation against the corresponding
weight row at the configured precision. It checks handshake signals and
packed rows after every rising edge, including the first valid cycle,
the final transfer and the one-cycle done pulse.

For integration, configure a virtual `sa_vip_if` under `vif`, set the
agent's `is_active` to `UVM_PASSIVE` and assert reset across a rising edge.
Finish in idle after at least one complete matrix.

## Verified configurations

Verilator 5.054 passed both modes at seeds 123 and 19 for each configuration.
Widths are activation, weight and accumulator bits.

| Rows × columns × K | Widths | Signed | INPUT_SKEW |
|---|---|---|---|
| 4 × 4 × 4 | 8/8/32 | Yes | 1 |
| 2 × 3 × 3 | 4/4/8 | No | 0 |
| 3 × 2 × 7 | 5/3/8 | Yes | 1 |
