# Radix Tree SV UVM VIP

Use Verilator 5.054+ and the [DPI-enabled UVM setup](../../../Priority_Queue/vip/uvm/README.md#standalone-simulation).
Set `UVM_HOME` and `VERILATOR`, then run from the repository root.

```sh
make -C Radix_Tree/vip/uvm lint
make -C Radix_Tree/vip/uvm sim TEST=radix_vip_test SEED=123
make -C Radix_Tree/vip/uvm run TEST=radix_vip_passive_test SEED=19
```

The `run` target reuses the compiled binary. Rebuild with `sim` and
a distinct `SIM_BUILD` when changing `DEPTH`, `KEY_WIDTH` or `VALUE_WIDTH`.

The active test drives transactions through a sequencer. The passive
test uses an external driver and checks that the agent creates neither
driver nor sequencer. For integration, configure a virtual `radix_vip_if`
as `vif` and set `is_active=UVM_PASSIVE`.

The scoreboard indexes an associative array by canonical prefix and
length. It tries candidate lengths from longest to shortest for LPM.
It checks response data, count, status flags, traversal time and
stability during stalls. Each test exercises route fallback, capacity,
updates and 400 randomized commands.

Verilator 5.054 passed active and passive runs with seeds 123 and 19
at the default 8 routes, 32-bit keys and 16-bit values. The scoreboard
checked 1,708 transactions across the four runs.
