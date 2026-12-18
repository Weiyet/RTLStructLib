# Ternary Content-Addressable Memory (TCAM)

A TCAM searches every valid entry in parallel. Each stored bit represents
zero, one or a wildcard. Use this block for ordered rules such as network
prefixes or packet filters. Use [Digital CAM](../Digital_CAM/README.md)
for exact keys when you do not need mask storage.

## Mask encoding

Write a binary key and a mask together. **A mask bit of 1 means ignore
that key bit.** For example, key `1010_0000` with mask `0000_1111` matches
`1010_0000` through `1010_1111`. The ignored key bits may hold either value.
Use binary inputs even for wildcards.

```systemverilog
hit = valid && (((search_key ^ key) & ~mask) == '0);
```

An all-zero mask selects exact matching. An all-one mask matches every
query while the slot is valid. Masks may also have noncontiguous ones.

## Example with overlapping IPv4 routes

The **lowest matching address wins**. For longest-prefix routing, put
longer prefixes at lower addresses. The hardware does not rank masks.

| Address | Rule | Key (hex) | Mask (hex) | Payload |
|---:|---|---|---|---|
| 0 | 192.168.1.0/24 | C0A80100 | 000000FF | Port A |
| 1 | 192.168.0.0/16 | C0A80000 | 0000FFFF | Port B |
| 2 | Default | 00000000 | FFFFFFFF | Port C |

With only these three entries valid, searching for `192.168.1.100` hits
all three. The low bits of `match_vec` are `111`, `multi_match` is high
and `match_data` selects Port A. If slot 0 is invalidated on that same edge,
the response still selects A. Repeating the lookup selects B with bits `110`.

## Integration and timing

Instantiate `tcam` from [src/tcam.sv](src/tcam.sv) or use
[src/rtl_list.f](src/rtl_list.f) from the source directory.
Parameters `DEPTH=16`, `KEY_WIDTH=32` and `DATA_WIDTH=64` must be positive.
Address width is `max(1, ceil(log2(DEPTH)))`. Depth one and non-power-of-two
depths are supported.

The block accepts one lookup and one addressed update on each rising
edge of `clk`. Registered results are visible after that edge. A lookup
always sees the **pre-update** contents. There is no backpressure.

| Signals | Behavior |
|---|---|
| `rst` | Active-high asynchronous reset clears outputs and valid bits. Stored words remain inaccessible until rewritten after reset. |
| `write_en`, `write_addr` | Replace the addressed slot and set its valid bit. |
| `write_key`, `write_mask`, `write_data` | Write both `KEY_WIDTH` vectors and the `DATA_WIDTH` payload together. |
| `invalidate` | Clear the slot at `write_addr`, taking priority over write. Clearing an empty slot succeeds. |
| `update_error` | An update targeted an address outside the table. Contents remain unchanged. |
| `search_en`, `search_key` | Look up a binary `KEY_WIDTH` query. |
| `result_valid`, `match`, `multi_match` | A lookup completed, at least one hit, and at least two hits, respectively. |
| `match_vec` | One bit per slot, with bit 0 corresponding to address 0. |
| `match_addr`, `match_data` | Address and payload of the lowest hit. |

A miss asserts only `result_valid` among search outputs. Idle cycles clear
all search outputs. An update error is independent of the lookup result.

## Verification

Run from the repository root. Set `PDK_ROOT` per the
[SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C TCAM/tb/sv sim netlist_sim SEED=123
make -C TCAM/tb/sv netlist_sim TECH=sky130 SEED=19
make -C TCAM/tb/cocotb DEPTH=3 KEY_WIDTH=4 DATA_WIDTH=3 SIM_BUILD=sim_build/small
```

The SV bench checks individual mask bits, simultaneous updates, every hit
vector at depths up to eight and 1,000 randomized cycles. The cocotb bench
uses a bit-by-bit model and checks all key, mask and query combinations
for key widths up to four. It also tests asynchronous reset between clock
edges and overlapping routes at 32-bit key width with at least three slots.

See the [SV UVM](vip/uvm/README.md) and [pyUVM](vip/pyuvm/README.md)
guides for active and passive tests.

## Synthesis and gate-level results

The balanced selection tree carries each winning address and payload
together. Relative to Digital CAM, each slot adds `KEY_WIDTH` mask bits
and logic to suppress mismatches. At the default dimensions this adds
512 storage bits and increases estimated SKY130 cell area by 21.9%.

| Depth | Key bits | Payload bits | Digital CAM (µm²) | TCAM (µm²) |
|---:|---:|---:|---:|---:|
| 1 | 1 | 1 | 271.51 | 309.05 |
| 5 | 13 | 17 | 7,563.50 | 9,660.52 |
| 8 | 8 | 8 | 6,790.26 | 8,654.55 |
| 16 | 32 | 64 | 69,132.55 | 84,283.33 |

Yosys 0.9 summed SKY130 HD TT Liberty cell areas before placement and
routing. Compare columns within a row because the widths vary. Functional
Xilinx and SKY130 netlists passed the SV bench for all four rows with
seeds 123 and 19. These simulations do not establish a maximum clock rate.
