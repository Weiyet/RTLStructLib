# Dual Edge Flip Flop
## Overview
This Verilog module implements a dual-edge triggered flip-flop that can capture data on both the positive and negative edges of the clock signal. This design effectively doubles the data throughput rate compared to traditional single-edge flip-flops by utilizing both clock transitions for data latching operations.

## Parameters
| Parameter    | Description                           | Default |
|-------------|---------------------------------------|---------|
| DATA_WIDTH  | Width of data bus in bits             | 8       |
| RESET_VALUE | Reset value of flops                  | 0       |

## Port Descriptions
### Input Ports
| Port               | Width       | Description                                    |
|-------------------|-------------|------------------------------------------------|
| clk               | 1           | System clock signal                            |
| rst_n             | 1           | Active-low asynchronous reset signal           |
| data_in           | DATA_WIDTH  | Input data to be latched                       |
| pos_edge_latch_en | DATA_WIDTH  | Per-bit latch enable for positive clock edge  |
| neg_edge_latch_en | DATA_WIDTH  | Per-bit latch enable for negative clock edge  |

### Output Ports
| Port     | Width      | Description                    |
|----------|------------|--------------------------------|
| data_out | DATA_WIDTH | Latched output data           |


## Usage Example
Below shows a simple usage of a counter that increments on both edges of the clock.
```verilog
always @ (*) begin
  if (data_out <= {(DATA_WIDTH){1'b1}}) input_data <= data_out + 1;
  else input_data <= data_out;
end

dual_edge_ff #(
    .DATA_WIDTH(16),
    .RESET_VALUE(16'h0000)
) dual_ff_inst (
    .clk(system_clk),
    .rst_n(system_rst_n),
    .data_in(input_data),
    .pos_edge_latch_en(16'hFFFF),  // Enable all bits on positive edge
    .neg_edge_latch_en(16'hFFFF),  // Enable all bits on negative edge
    .data_out(output_data)
);
```

## Build and functional gate-level simulation

Use the shared SV bench in Linux/WSL:

```sh
make -C Dual_Edge_FF/tb/sv sim DATA_WIDTH=8 RESET_VALUE=165 SEED=123
make -C Dual_Edge_FF/tb/sv netlist_sim TECH=sky130 DATA_WIDTH=8 RESET_VALUE=165 SEED=123
```

Configure the external library using the
[root SKY130 guide](../README.md#sky130-synthesis-and-functional-gls).
Legacy `DUT_DATA_WIDTH` and `DUT_RESET_VALUE` overrides take precedence in
both simulation and synthesis. Keep these values identical when reusing a
netlist with `SKIP_SYNTH=1`.

The bench checks positive-only, negative-only and dual-edge captures,
100 randomized per-bit enable pairs, disabled hold, and asynchronous reset.
Unknown output bits fail the comparisons. A deliberately incorrect per-bit
enable connection was rejected by the new scoreboard; forced timeouts also
return nonzero status.

Yosys 0.9 / Icarus SKY130 HD TT validation passed widths/reset values 1/1
and 8/165 with seeds 123 and 19, plus legacy overrides 3/5 with seed 123.
The first two configurations also passed RTL simulation. Xilinx GLS passed
width 3 with zero reset. The installed Yosys 0.9 Xilinx `cells_map.v` has
misspelled asynchronous-set cell names (`$_DFF_PP1`/`$_DFF_NP1`, missing
trailing underscores), so nonzero reset fails that mapping flow. Use SKY130
for the validated nonzero-reset cases; other Yosys versions were not tested.
GLS is functional, without SDF annotation or dual-edge timing sign-off.
