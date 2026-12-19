# Binary Search Tree pyUVM VIP

Install the shared dependencies and run with Icarus from the repository root.

```sh
python3 -m pip install -r Binary_Search_Tree/vip/pyuvm/requirements.txt
make -C Binary_Search_Tree/vip/pyuvm DEPTH=5 KEY_WIDTH=13 VALUE_WIDTH=17 SEED=123 SIM_BUILD=sim_build/d5
```

Use separate build directories for different configurations. The default
target runs `bst_vip_active_test` with the shared sequencer and
`bst_vip_passive_test` with external stimulus. Set `TESTCASE` to run one.

The monitor samples handshakes at rising edges. A dictionary scoreboard
predicts mutations, exact matches and minimum qualifying keys. It checks
response data, errors, occupancy and stability through randomized stalls.
The driver limits traversal to `DEPTH+1` cycles.

Directed operations cover successor deletion, lower bounds, descending
inserts, updates at capacity and deletion. Each test then drives 400
seeded commands.

Both modes passed with seed 123 at depth/key/value widths of 1/1/1,
3/40/65, 5/13/17, 8/16/32 and 17/8/8. Both detected separate five-node
faults that dropped a successor's right subtree or reversed the lower-bound
comparison.
