# Radix Tree

`radix_tree` is a compressed binary trie for longest-prefix matching (LPM).
It stores an unsigned key prefix and a value per route. Insert routes in
any order. The hardware follows the query from its most significant bit
and remembers the most specific route it visits.

Use [TCAM](../TCAM/README.md) for parallel matching with arbitrary
wildcards and address priority. This block accepts contiguous prefixes
and uses a multi-cycle walk to select the longest match.

## IPv4 example

For a 32-bit key, put the first octet in bits 31 through 24. Insert these
three routes into an empty tree with at least three slots.

| Route | `req_key` (hex) | `req_len` | `req_value` (port) |
|---|---|---:|---:|
| 192.168.1.0/24 | C0A80100 | 24 | 3 |
| Default | 00000000 | 0 | 1 |
| 192.168.0.0/16 | C0A80000 | 16 | 2 |

An LPM query for `192.168.1.100` (`C0A80164`) returns `C0A80100`, length
24 and port 3. Delete the /24 and the same query selects port 2. Delete
the /16 and it selects port 1. Exact search for the deleted /24 reports
a miss even while the default route exists.

## Interface

Use [src/rtl_list.f](src/rtl_list.f) from the source directory. The
defaults are `DEPTH=8` routes, `KEY_WIDTH=32` bits and `VALUE_WIDTH=16`
bits. All three parameters must be positive. Both length ports use
`$clog2(KEY_WIDTH+1)` bits. A prefix of length zero matches every key.
A full-width prefix matches a single key.

| `req_op` | Request | Successful response |
|---:|---|---|
| 0 | Insert or update | Written prefix and new value |
| 1 | Delete | Removed prefix and old value |
| 2 | Find exact prefix | Stored prefix and value |
| 3 | Longest-prefix match | Longest stored prefix matching `req_key` and its value |

For operations 0 through 2, `req_len` selects the significant high bits
of `req_key`. Host bits are ignored. Updating `192.168.1.99/24` replaces
the value for `192.168.1.0/24`, even at capacity. Only operation 0 uses
`req_value`. Operation 3 ignores `req_len` and searches the entire key.

Successful responses clear `rsp_error` and return `rsp_key` with host bits
zeroed, `rsp_len` and `rsp_value`. A miss, a new route at capacity or an
out-of-range length on operations 0 through 2 sets `rsp_error`, zeros
all three fields and preserves the table.

### Timing

- Assert synchronous active-high `rst` across a rising edge before use.
  Reset empties the tree and cancels any operation or pending response.
- Hold request fields until a rising edge with `req_valid && req_ready`.
  Only one command can be outstanding.
- `rsp_valid` asserts 1 to `DEPTH+1` clocks after acceptance. The response
  stays stable until a rising edge with `rsp_valid && rsp_ready`. The
  next request can transfer on the following edge.
- `count` uses `$clog2(DEPTH+1)` bits and counts stored routes. It changes
  when an update commits. `full` and `empty` track the count.

## Hardware organization

Each node holds a canonical prefix, length, optional payload and two child
links. The controller compares one compressed prefix per cycle and selects
a child using the next query bit. A mismatch ends the walk. A new covering
prefix becomes an ancestor of the old subtree. Divergent prefixes require
a new leaf and a fork at their first differing bit, allocated on successive
cycles.

Deleting a route with two children leaves its node as a fork. A node with
one child is bypassed. Removing a leaf also collapses its parent if that
parent has no route. Each route-less fork therefore has two children.
At most `DEPTH-1` such forks are needed, so the bitmap manages
`2*DEPTH-1` physical slots. The null link equals the number of slots.

## Verification

Run from the repository root. Set `PDK_ROOT` per the
[SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).

```sh
make -C Radix_Tree/tb/sv sim SEED=123
make -C Radix_Tree/tb/sv netlist_sim TECH=xilinx SEED=19
make -C Radix_Tree/tb/sv netlist_sim TECH=sky130 SEED=123
make -C Radix_Tree/tb/cocotb DEPTH=4 KEY_WIDTH=3 VALUE_WIDTH=8 SIM_BUILD=sim_build/d4 SEED=19
```

The SV bench scans a flat route table and includes 600 randomized commands.
The cocotb bench uses address intervals and walks the RTL links to check
ordering, compression, allocation and payloads. The four-route command
above tests all eight query keys for each of 99 subsets of up to four
routes drawn from /0, /1 and /2. See the [SV UVM](vip/uvm/README.md) and
[pyUVM](vip/pyuvm/README.md) guides for active and passive verification.

### Synthesis and functional simulation

The SV bench passed on RTL and on both Xilinx and SKY130 HD TT netlists
for each row with seeds 123 and 19. The SV RTL bench also passed at
depth/key bits/value bits of 4/3/8 and 17/8/8. The cocotb bench passed
all six configurations with both seeds. Verilator lint passed all six.

| Routes | Key bits | Value bits | Physical slots | SKY130 cell area (µm²) |
|---:|---:|---:|---:|---:|
| 1 | 1 | 1 | 1 | 1,337.53 |
| 3 | 40 | 65 | 5 | 36,322.34 |
| 5 | 13 | 17 | 9 | 21,974.83 |
| 8 | 32 | 16 | 15 | 45,013.17 |

All slots include payload storage, even when used as forks. Both width
and capacity affect area. Yosys 0.9 reports the sum of Liberty cell areas
before placement and routing. Functional simulation does not establish
maximum clock frequency.
