# Digital CAM pyUVM VIP

Install the shared dependencies and run from the repository root with Icarus.

```sh
python3 -m pip install -r Digital_CAM/vip/pyuvm/requirements.txt
make -C Digital_CAM/vip/pyuvm DEPTH=5 KEY_WIDTH=13 DATA_WIDTH=17 SEED=123 SIM_BUILD=sim_build/d5
```

Use a fresh build directory for each configuration. The default target runs
`cam_vip_active_test` through the shared sequencer and `cam_vip_passive_test`
with external stimulus. Use `TESTCASE` to select a single test.

A dictionary keyed by slot models the CAM. Each cycle the scoreboard checks
the complete match vector, lowest matching address, payload, multiple-hit
flag, response validity and update error before changing the model.
Directed requests cover duplicate keys, simultaneous lookup and overwrite,
invalidation priority, reset and out-of-range addresses where representable.
Each test follows with 500 seeded write/search pairs.

Both modes passed with seed 123 at depth/key/payload widths of 1/1/1,
5/13/17, 16/32/64 and 33/40/65. Both rejected a reversed priority encoder
in a five-slot test.
