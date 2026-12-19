# Bloom Filter

A Bloom filter answers one question about a key. **Could this key have
been inserted since the last clear?** A negative result rules it out.
A positive result may be a collision. For example, use the filter to skip
unnecessary [Hash Table](../Hash_Table/README.md) reads. Confirm positive
results in the table whenever exact membership matters.

## Interface and timing

Instantiate `bloom_filter` from [src/bloom_filter.sv](src/bloom_filter.sv)
or use [src/rtl_list.f](src/rtl_list.f) from the source directory.

| Parameter | Default | Meaning |
|---|---:|---|
| `KEY_WIDTH` | 32 | Positive width in bits of each binary key |
| `INDEX_WIDTH` | 6 | Address width of each bank, from 1 through 16 |

The filter accepts one insert and one independent query per rising edge of
`clk`. There is no backpressure. Sample the registered result after that
edge. Each query sees the bit arrays **before** a simultaneous insertion.

| Signals | Behavior |
|---|---|
| `rst`, `clear` | Synchronous active-high controls. Either clears both banks and outputs and suppresses both requests on that edge. |
| `insert_en`, `insert_key` | Set one bit in each bank. Reinserting a key leaves both bits set. |
| `query_en`, `query_key` | Check the two bits for this key. Zero is a valid key. |
| `result_valid` | High for each completed query, including misses. |
| `possibly_present` | High only when the query is valid and both bits were set. |

Assert reset or clear across a rising edge before use. When no query is
requested, both outputs return to zero. Inserting and querying the same
key in an empty filter gives a miss. Query it again on the next edge for
a hit. Insertions never remove earlier keys. Individual deletion would
risk clearing bits shared with other keys, so this block supports only
whole-filter clear.

## Hardware and collisions

Two register banks each contain `2^INDEX_WIDTH` bits, for 128 storage
bits by default. Each key passes through a combinational CRC calculation
using polynomial `0x04C11DB7`, MSB first, starting at zero without reflection
or a final XOR. Bank A takes `INDEX_WIDTH` bits starting at CRC bit 0.
Bank B takes the same number starting at bit 16. The two indices come
from the same CRC and can be correlated for structured inputs.

For the default widths, the following sequence produces a false positive.

| Operation after clear | A index | B index | Result |
|---|---:|---:|---|
| Insert 65 | 0 | 7 | Sets A[0] and B[7] |
| Query 0 | 0 | 0 | Definitely absent |
| Insert 70 | 5 | 0 | Sets A[5] and B[0] |
| Query 0 | 0 | 0 | Possibly present, although 0 was never inserted |

When both banks fill, every query hits. To reduce collisions, increase
`INDEX_WIDTH` or clear and rebuild from the authoritative set. Each extra
index bit doubles storage. Wider keys also extend the CRC logic. Check
synthesis and timing for the intended dimensions.

## Verification

Run from the repository root. Set `PDK_ROOT` per the
[SKY130 setup](../README.md#sky130-synthesis-and-functional-gls).
Use separate build directories when changing parameters.

```sh
make -C Bloom_Filter/tb/sv sim netlist_sim SEED=123
make -C Bloom_Filter/tb/sv netlist_sim TECH=sky130 SEED=19
make -C Bloom_Filter/tb/cocotb SEED=123
```

The SV testbench checks a known CRC vector, one-hot keys, duplicate
insertion, clear priority and 1,000 randomized cycles. The cocotb bench
tracks inserted keys separately from its two index sets so it can detect
false negatives and check expected collisions. See the [SV UVM](vip/uvm/README.md)
and [pyUVM](vip/pyuvm/README.md) guides for active and passive tests.

At the default widths, inserting keys 0 through 63 fills both banks.
The cocotb test checks that saturation causes hits for keys 0 through 127.
In a separate run after clear, the bench uses Python's `random.Random(123)`
to sample 4,112 distinct 32-bit keys. Inserting the first 16 and querying
the rest produced 193 false positives out of 4,096 queries (4.71%).
This measurement depends on the input distribution and filter occupancy.

### Synthesis and gate-level results

The SV bench passed on RTL, Xilinx and SKY130 HD TT netlists with seeds
123 and 19 for each row. Yosys 0.9 estimates summed Liberty cell area
before placement and routing. Functional simulation does not establish
maximum clock frequency.

| Key bits | Index bits | Total filter bits | SKY130 area (µm²) |
|---:|---:|---:|---:|
| 1 | 1 | 4 | 195.19 |
| 13 | 3 | 16 | 1,219.92 |
| 32 | 6 | 128 | 8,450.60 |
| 65 | 5 | 64 | 13,046.26 |

The SV RTL bench also passed at 40 key bits and 8 index bits with both
seeds and at 32 key bits and 16 index bits with seed 19.
