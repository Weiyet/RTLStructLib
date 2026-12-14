# Deque

A synchronous double-ended queue accepts one command per rising clock edge when
`valid && ready`. Set `push` for insertion and clear it for removal. Set
`back` to select the back end and clear it for the front. Pushes sample
`data_in`. The combinational `data_out` shows the selected end before the
edge and reads zero while empty.

Full queues stall pushes and empty queues stall pops. Active-low synchronous
reset clears the occupancy and deasserts ready while held low.
`DEPTH` and `DATA_WIDTH` accept positive integers. The circular buffer
wraps explicitly for non-power-of-two depths.

## Verification

Run from the repository root. Use a fresh `SIM_BUILD` when changing parameters.

```bash
make -C Deque/tb/sv sim netlist_sim DEPTH=5 SEED=123
make -C Deque/tb/cocotb DEPTH=5 DATA_WIDTH=13 SEED=123 SIM_BUILD=sim_build/d5w13
```

The cocotb bench compares both ends against Python's `collections.deque`.
It exercises blocked commands, idle peeks, wraparound in both directions,
reset while full, and 1,000 randomized cycles.

The [SV UVM VIP](vip/uvm/README.md) runs with Verilator. The
[pyUVM VIP](vip/pyuvm/README.md) runs active and passive tests with Icarus.

### SKY130 functional simulation

Set `PDK_ROOT` as described in the [SKY130 setup](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C Deque/tb/sv sim netlist_sim TECH=sky130 DEPTH=3 DATA_WIDTH=65 SEED=19
```

RTL and SKY130 HD TT netlists passed with seeds 123 and 19 at depth/width
pairs 1/1, 5/13, 8/8 and 3/65. The SV bench fills every data bit with
random stimulus, wraps both pointers in each direction and resets a full queue.
