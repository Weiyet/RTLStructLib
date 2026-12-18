# Digital CAM

A content-addressable memory (CAM) takes a search key and reports which
entries match. This block implements a fully associative binary CAM in
synthesizable SystemVerilog. Each valid slot compares its entire key in
parallel. A balanced tree selects the lowest matching address and its
payload together.

## Digital, ternary and analog CAM

CAM describes a lookup by content. The matching rule and the circuit that
implements it are separate choices. For example, a binary CAM can use a
voltage-sensing circuit internally while accepting only digital keys.

| Memory | Stored condition | Example |
|---|---|---|
| Binary CAM (this block) | Exact bit equality | `1010` matches only `1010` |
| Ternary CAM (TCAM) | Each bit can also be a wildcard | `10X0` matches `1000` and `1010` |
| Analog CAM (aCAM) | A programmable continuous range in a range-matching cell | An input of 0.5 V falls inside a stored 0.4–0.6 V window |

A custom binary or ternary CAM macro can use analog sensing internally.
In a conventional NOR-style cell array, the circuit precharges a shared
match line for each word. A mismatching bit discharges the line. A sense
amplifier reads the voltage to produce a digital match decision.
[CAM circuit tutorial](https://www.pagiamtzis.com/cam/camintro/)

An analog CAM can encode the comparison thresholds themselves in device
conductances. A cell then tests whether an input voltage falls within the
programmed interval. [Li et al., *Analog content-addressable memories with memristors*](https://www.nature.com/articles/s41467-020-15254-4)

`digital_cam` implements exact equality with digital logic. Yosys can map it
to FPGA resources or standard cells. The SKY130 results below measure this
RTL implementation. Custom match lines, sense amplifiers and analog
thresholds require a separate circuit design.

## Comparison with Hash Table

The default [Hash Table](../Hash_Table/README.md) maps keys to eight buckets
and checks one entry per clock. Keys 1, 9, 17, 25 and 33 all map to bucket 1.
Its four slots fill before the fifth key arrives. Here the caller can write
those keys into any five distinct addresses. The cost is one comparator per
slot plus priority and data selection logic. Search fanout and selection
delay grow with depth.

## How the selection tree works

Each leaf reports one slot's hit, address and payload. Each pair passes
the lower-address result up the tree if that half has a hit. Otherwise it
passes the higher-address result. A pair reports multiple hits when either
half already has multiple hits or both halves have a hit. Unused leaves at
non-power-of-two depths always miss. A one-slot CAM needs no selection stage.

The tree replaces a serial priority encoder followed by a payload read.
With 32-bit keys and 64-bit payloads, Yosys 0.9 reported these longest
combinational paths in generic logic levels before technology mapping.

| Depth | Serial encoder (`dd41ff8`) | Balanced tree |
|---:|---:|---:|
| 5 | 19 | 13 |
| 16 | 28 | 16 |
| 33 | 46 | 19 |
| 64 | 78 | 20 |

To reproduce a row, change `DEPTH` in this command from the repository root.

```sh
yosys -p 'read_verilog -sv Digital_CAM/src/digital_cam.sv; chparam -set DEPTH 64 digital_cam; synth -top digital_cam -noabc; ltp -noff'
```

These counts exclude routing and cell delays. At depth 16 the shorter
path costs about 4.3% more estimated SKY130 HD cell area, increasing from
66,307.34 to 69,132.55 µm².

## Interface and timing

Use [src/rtl_list.f](src/rtl_list.f) from the source directory. Defaults are
`DEPTH=16`, `KEY_WIDTH=32` and `DATA_WIDTH=64`. All three must be positive.
Address width is `max(1, ceil(log2(DEPTH)))`. Depth one and non-power-of-two
depths are supported.

The block samples one search and one addressed update per rising edge.
Results are registered and visible after that edge. A simultaneous search
sees the **pre-update** contents. The next search sees the update.

| Signals | Behavior |
|---|---|
| `rst` | Active-high asynchronous reset invalidates every slot and clears outputs. Writes during reset may change internal storage, but no slot becomes valid until written after reset. |
| `write_en`, `write_addr`, `write_key`, `write_data` | Write or replace a slot and set its valid bit. The caller chooses the address. |
| `invalidate` | Clear the valid bit at `write_addr`. Takes priority over a simultaneous write. Clearing an empty slot succeeds. |
| `update_error` | An update targeted an address at or above `DEPTH`. Storage holds its prior contents. |
| `search_en`, `search_key` | Request exact matching. Zero is a valid key. |
| `result_valid`, `match`, `multi_match` | A search completed, at least one slot matched, and two or more slots matched, respectively. |
| `match_vec`, `match_addr`, `match_data` | Bit i reports a hit at slot i. Address and payload come from the lowest hit. |

A miss asserts only `result_valid` among the search outputs. An idle search
cycle clears all search outputs. Consume each response before the next edge.

For example, write the same key to slots 1 and 3 in a four-entry CAM.
Searching that key while invalidating slot 1 returns `match_vec=4'b1010`,
`multi_match=1` and slot 1's payload. Repeating the search returns
`4'b1000`, `multi_match=0` and slot 3's payload.

## Verification

The [SV UVM VIP](vip/uvm/README.md) and [pyUVM VIP](vip/pyuvm/README.md)
support active and passive operation. Both model lookup before update and
check every matching slot as well as the selected payload.

Run from the repository root. Set `PDK_ROOT` using the [SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C Digital_CAM/tb/sv sim netlist_sim SEED=123
make -C Digital_CAM/tb/sv netlist_sim TECH=sky130 SEED=123
make -C Digital_CAM/tb/cocotb DEPTH=33 KEY_WIDTH=40 DATA_WIDTH=65 SEED=19 SIM_BUILD=sim_build/wide
```

The SV bench checks directed operations and 1,000 randomized cycles.
For depths up to eight it also exercises all `2^DEPTH` hit vectors.
The cocotb dictionary model also checks each key bit and asynchronous reset
between edges. Use a separate build directory per configuration.

The SV bench passed on RTL and both Xilinx and SKY130 netlists for all
four configurations below with seeds 123 and 19. Both standalone RTL
benches also passed at 33/40/65 (seed 19) and 64/32/64 (seed 123),
listed as depth/key bits/payload bits.

| Depth | Key bits | Payload bits | SKY130 HD TT cell area (µm²) |
|---:|---:|---:|---:|
| 1 | 1 | 1 | 271.51 |
| 5 | 13 | 17 | 7,563.50 |
| 8 | 8 | 8 | 6,790.26 |
| 16 | 32 | 64 | 69,132.55 |

Yosys 0.9 estimates the summed Liberty area before placement and routing.
The configurations vary in both depth and word width. Functional
gate-level simulation verifies logic behavior without establishing a maximum
clock frequency.
