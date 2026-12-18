# Reorder Buffer (ROB)

`reorder_buffer` lets work finish out of order while delivering results in
allocation order. For example, a short arithmetic operation can finish
before an older memory read. The ROB holds the arithmetic result until
the read retires. Each entry holds one result and its completion state.

## Integration

Use [src/rtl_list.f](src/rtl_list.f) from the source directory. All three
parameters are positive integers. Depth one and non-power-of-two depths
are supported.

| Parameter | Default | Purpose |
|---|---:|---|
| `DEPTH` | 8 | Maximum outstanding allocations, including completed entries |
| `DATA_WIDTH` | 32 | Bits per result |
| `GEN_WIDTH` | 4 | Generation bits in each tag |

A tag concatenates the generation and a slot index of width
`max(1, ceil(log2(DEPTH)))`. Capture the **entire tag** on allocation and
return it with the result. The circular allocator skips unused slot codes.

## Cycle contract

Sample the following combinational handshakes **before the rising edge**
of `clk`. One allocation, one completion and one retirement may all occur
on the same edge.

| Signals | Behavior |
|---|---|
| `alloc_valid`, `alloc_ready`, `alloc_tag` | Reserve the offered tag when both handshake signals are high. Hold the request until accepted or canceled. The tag reads zero when blocked. |
| `complete_valid`, `complete_tag`, `complete_data` | Present one completion for one cycle. The target must already be allocated and unfinished before the edge. |
| `complete_error` | A presented tag is out of range, unallocated, already completed or has the wrong generation. The ROB ignores that completion. Other transfers can proceed. |
| `retire_valid`, `retire_ready`, `retire_tag`, `retire_data` | Transfer the oldest completed head when both handshake signals are high. A pending head blocks all younger results. Tag and data hold during stalls and read zero when invalid. |
| `count` | Registered occupancy, width `ceil(log2(DEPTH+1))`. Completion alone leaves it unchanged. |
| `flush`, `rst` | Active-high synchronous controls. Either suppresses all transfers and errors while asserted and clears occupancy at the edge. Reset has priority. |

A completed head becomes eligible to retire on the **following** edge.
At full occupancy, retirement makes room for an allocation on that same
edge. This creates a combinational path from `retire_ready` to `alloc_ready`.
A completion for the replacement entry must wait until a later edge.

### Example with two slots

| Edge | Allocation | Completion | Retirement | Count after edge |
|---:|---|---|---|---:|
| 1 | A, tag 0 | — | — | 1 |
| 2 | B, tag 1 | — | — | 2 |
| 3 | — | B | Blocked by A | 2 |
| 4 | — | A | — | 2 |
| 5 | C, tag 2 | — | A | 2 |
| 6 | — | C | B | 1 |
| 7 | — | — | C | 0 |

### Flush and tag reuse

Flush discards **all** entries, including stalled results. It preserves
the next allocation tag. The generation increments whenever allocation
wraps past the last slot. A late completion for a discarded operation is
rejected until the identical tag is allocated again.

**Tag lifetime is finite.** The same tag repeats after
`DEPTH * 2^GEN_WIDTH` successful allocations (128 by default).
Choose enough generation bits or cancel outstanding work upstream so
stale replies cannot survive until tag reuse. Reset restarts tag numbering
at zero, so reset or drain completion sources with the ROB.

## Verification

Run from the repository root. Use separate build directories when changing
parameters. For SKY130 set `PDK_ROOT` per the
[SKY130 setup](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C Reorder_Buffer/tb/sv sim netlist_sim SEED=123
make -C Reorder_Buffer/tb/sv netlist_sim TECH=sky130 SEED=19
make -C Reorder_Buffer/tb/cocotb DEPTH=5 DATA_WIDTH=13 GEN_WIDTH=2 SIM_BUILD=sim_build/d5
```

The SV bench uses a shifting list and 2,000 randomized cycles. The cocotb
bench models outstanding tags in allocation order, flushes every occupancy
and checks 1,500 randomized cycles. Both sample transfers before the edge
and check the updated count afterwards. See the [SV UVM](vip/uvm/README.md)
and [pyUVM](vip/pyuvm/README.md) guides for active and passive tests.

### Synthesis and functional simulation

RTL, Xilinx and SKY130 HD TT netlists passed with seeds 123 and 19 for
each row. Yosys 0.9 estimates the summed Liberty cell area before placement
and routing. Functional simulations do not measure maximum clock rate.

| Depth | Data bits | Generation bits | SKY130 area (µm²) |
|---:|---:|---:|---:|
| 1 | 1 | 1 | 367.85 |
| 3 | 65 | 1 | 8,013.94 |
| 5 | 13 | 2 | 4,011.35 |
| 8 | 32 | 4 | 12,444.44 |

The SV RTL bench also passed at depth 17 with 40-bit results and three
generation bits using both seeds.
