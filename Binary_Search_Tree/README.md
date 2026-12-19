# Binary Search Tree

`binary_search_tree` is a bounded, unsigned key/value map. It supports
exact lookup and **lower bound**, which returns the smallest stored key
greater than or equal to a query. For example, given keys 2, 6 and 9,
a lower-bound request for 4 returns 6 and its value. An exact search for
4 reports a miss.

## Interface

Use [src/rtl_list.f](src/rtl_list.f) from the source directory. Defaults
are `DEPTH=8`, `KEY_WIDTH=16` and `VALUE_WIDTH=32`. All must be positive.
Depth one and non-power-of-two depths are supported. Zero and all-ones
keys and values are valid.

| `req_op` | Command | Successful response |
|---:|---|---|
| 0 | Insert or update | Written key and new value |
| 1 | Delete | Removed key and previous value |
| 2 | Find | Exact key and stored value |
| 3 | Lower bound | First key at or above the request and its stored value |

A new key at capacity, a missing delete or find, or a lower bound above
the maximum sets `rsp_error`. Errors return zeros for `rsp_key` and
`rsp_value` and preserve the tree. Updating an existing key works even
when full. Only insertion and update use `req_value`.

### Timing and backpressure

- Assert active-high synchronous `rst` across a rising edge before use.
  Reset empties the tree and cancels traversal or a pending response.
- Present `req_op`, `req_key` and `req_value` with `req_valid`. Hold them
  until `req_valid && req_ready` at a rising edge of `clk`.
- The result becomes valid 1 through `DEPTH+1` clocks after acceptance.
  Sample `rsp_error`, `rsp_key` and `rsp_value` only with `rsp_valid`.
  They remain stable until a rising edge with `rsp_valid && rsp_ready`.
- Only one command can be outstanding. The next request can transfer
  on the edge after the response handshake. `count` uses
  `ceil(log2(DEPTH+1))` bits. It changes when a node is linked or
  unlinked, before the response is consumed. `full` and `empty` track it.

## Hardware organization

Each physical slot stores a key, value and two child pointers. A bitmap
selects the lowest free slot. The root and child links use `DEPTH` as
the null pointer, so the entire key space stays available. Reset clears
the root and allocation state without resetting the node memories.

The controller visits one node per cycle. Lower-bound lookup remembers
the most recent larger key on a left turn. Reaching a null link returns
that candidate or a miss. Insertion at a null link takes one extra cycle.

Deletion bypasses a node with at most one child. For two children, the
controller finds the smallest key in the right subtree, copies that entry
into the victim and reconnects the successor's right child. For example,
insert 4, 2, 8, 6 and 7, then delete 4. The new root is 6 and 7 becomes
the left child of 8. The response still contains the original value for 4.

This tree is unbalanced. Sorted inserts can create a chain and a lookup
can visit every node. Prefer the [Hash Table](../Hash_Table/README.md)
when bucketed exact lookup fits the workload. The tree provides ordered
queries and a shared capacity across all keys.

## Verification

Run from the repository root. Use separate build directories per parameter
set. For SKY130 set `PDK_ROOT` per the
[SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C Binary_Search_Tree/tb/sv sim netlist_sim SEED=123
make -C Binary_Search_Tree/tb/sv netlist_sim TECH=sky130 SEED=19
make -C Binary_Search_Tree/tb/cocotb DEPTH=4 KEY_WIDTH=3 VALUE_WIDTH=8 SEED=19 SIM_BUILD=sim_build/d4
```

The SV bench checks against an unordered table and runs 600 randomized
commands. The cocotb bench uses sorted keys and binary search. The
four-node command above exercises all 24 insertion orders of four distinct
keys and deletes each possible target, checking lower bounds and slot
reuse in 96 cases. Both benches check the traversal bound and response
stability under stalls. See the [SV UVM](vip/uvm/README.md) and
[pyUVM](vip/pyuvm/README.md) guides for active and passive verification.

### Synthesis and gate-level results

Each configuration below passed the SV bench on RTL, Xilinx and SKY130
HD TT netlists with seeds 123 and 19. The area estimates sum the Liberty
cell areas reported by Yosys 0.9 before placement and routing. These
functional simulations do not establish a maximum clock frequency.

| Depth | Key bits | Value bits | SKY130 area (µm²) |
|---:|---:|---:|---:|
| 1 | 1 | 1 | 988.45 |
| 3 | 40 | 65 | 25,219.19 |
| 5 | 13 | 17 | 11,591.12 |
| 8 | 16 | 32 | 23,142.20 |

The SV RTL bench also passed at depth 17 with 8-bit keys and values
using both seeds.
