# AVL Tree

`avl_tree` is a bounded, self-balancing map with unsigned keys and opaque
values. It uses the [Binary Search Tree](../Binary_Search_Tree/README.md)
interface. Inserting keys 0 through 16 in order produced a tree of height
5 in the 17-slot RTL test. The same sequence forms a chain of height 17
in an unbalanced tree. The AVL controller spends extra cycles on updates
to keep future lookups short.

## Interface

Use [src/rtl_list.f](src/rtl_list.f) from the source directory. Defaults
are `DEPTH=8`, `KEY_WIDTH=16` and `VALUE_WIDTH=32`. All must be positive.
Depth one, non-power-of-two depths, zero keys and zero values are supported.

| `req_op` | Operation | Successful `rsp_key` and `rsp_value` |
|---:|---|---|
| 0 | Insert or update | Requested key and new value |
| 1 | Delete | Removed key and previous value |
| 2 | Find | Exact key and stored value |
| 3 | Lower bound | Smallest key at least `req_key` and its value |

Only operation 0 uses `req_value`. With keys 2, 6 and 9, a lower bound
of 4 returns key 6. A find for 4, a delete of 4 or a lower bound of 10
sets `rsp_error` and returns zero for both fields. A new key at capacity
also fails. Updating an existing key succeeds even when full.

### Handshakes

- Assert synchronous active-high `rst` across a rising edge of `clk`
  before use. Reset empties the tree and cancels traversal, rotations
  and any outstanding response.
- Hold the request fields and `req_valid` until a rising edge with
  `req_ready`. Only one operation can be outstanding.
- Consume the result on an edge with `rsp_valid && rsp_ready`. Response
  fields stay stable while stalled. The next request can transfer on
  the following edge.
- `count` uses `ceil(log2(DEPTH+1))` bits. It changes when the controller
  links or unlinks a slot. `full` and `empty` track that count. Use
  `req_ready` to determine when rebalancing has finished.

## Balancing and latency

Each slot stores a key, value, two child links and a height. Null links
use the reserved pointer `DEPTH` and have height zero. A leaf has height
one. A bitmap selects the lowest free slot. A stack records each visited
ancestor and the branch taken during descent.

After a structural change, the controller walks the stack back to the
root. When the two child heights differ by more than one, it rotates the
subtree and recomputes the demoted node's height before the promoted
node's height. Two-child deletion moves the in-order successor into the
deleted node, reconnects the successor's right child and repairs the entire
return path. A single deletion can require rotations at several ancestors.

| Imbalance | Example insertion order | Repair |
|---|---|---|
| Left-left | 3, 2, 1 | Rotate right |
| Right-right | 1, 2, 3 | Rotate left |
| Left-right | 3, 1, 2 | Rotate the left child left, then the parent right |
| Right-left | 1, 3, 2 | Rotate the right child right, then the parent left |

For starting height `h`, find and lower bound take at most `h+1` clocks
from acceptance to response validity. A balanced ancestor takes one
repair cycle, a single rotation takes five and a double rotation takes
eight. A conservative command bound is `9*h+1` clocks, excluding response
stalls. Shared transaction benches use `9*DEPTH+1` as a watchdog.

### Sorted-key example

In Icarus RTL simulation, each tree started empty, inserted keys 0
through `DEPTH-1` in order, then looked up each key once in that order.
The totals sum clocks from request acceptance to `rsp_valid` for each
command. They exclude handshake gaps.

| Depth / key bits / value bits | Tree | Insert cycles | Lookup cycles | Longest lookup |
|---|---|---:|---:|---:|
| 8 / 16 / 32 | BST | 36 | 36 | 8 |
| 8 / 16 / 32 | AVL | 58 | 21 | 4 |
| 17 / 8 / 8 | BST | 153 | 153 | 17 |
| 17 / 8 / 8 | AVL | 173 | 59 | 5 |

For the 17-key example, balancing cost 20 extra cycles during insertion
and saved 94 cycles in the first lookup pass. Results depend on key order.

## Verification

The [SV bench](../Binary_Search_Tree/tb/sv/tb.sv) and transaction VIPs
share the unbalanced tree's key/value model. The AVL [cocotb bench](tb/cocotb/tb.py)
also walks the RTL links, checks for cycles or lost nodes, compares the
allocation bitmap with reachable nodes, verifies strict key ordering and
recomputes every height and balance factor.

Run from the repository root. Set `PDK_ROOT` per the
[SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).
Use separate build directories for different configurations.

```sh
make -C AVL_Tree/tb/sv sim netlist_sim SEED=123
make -C AVL_Tree/tb/sv netlist_sim TECH=sky130 SEED=19
make -C AVL_Tree/tb/cocotb DEPTH=4 KEY_WIDTH=3 VALUE_WIDTH=8 SIM_BUILD=sim_build/d4
make -C AVL_Tree/tb/cocotb DEPTH=17 KEY_WIDTH=8 VALUE_WIDTH=8 SEED=19 SIM_BUILD=sim_build/d17
```

The standalone cocotb bench passed with seeds 123 and 19 at all four
configurations in the synthesis table plus the two shown above.
The four-node run checks all 24 insertion orders and four deletion
targets per order. The 17-node run includes a deletion requiring two
double rotations. See the [SV UVM](vip/uvm/README.md) and
[pyUVM](vip/pyuvm/README.md) guides for active and passive tests.

### Synthesis and functional simulation

The SV bench passed on RTL and on both Xilinx and SKY130 HD TT netlists
with seeds 123 and 19 for each configuration below. The 17-slot RTL
also passed both seeds with 8-bit keys and values.

Keep the controller's binary state encoding.
With Yosys 0.9, automatic one-hot recoding left `rsp_valid` unknown after
reset in the three-slot SKY130 netlist.

| Depth | Key bits | Value bits | SKY130 cell area (µm²) |
|---:|---:|---:|---:|
| 1 | 1 | 1 | 1,415.11 |
| 3 | 40 | 65 | 26,202.63 |
| 5 | 13 | 17 | 14,595.25 |
| 8 | 16 | 32 | 29,225.53 |

At the default dimensions, balancing adds about 26% to the
[BST cell area](../Binary_Search_Tree/README.md#synthesis-and-gate-level-results).
These estimates sum Liberty cell areas before placement and routing.
Functional simulation does not measure maximum clock frequency.
