module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import sa_vip_params::*;
    import sa_vip_pkg::*;

    bit clk;
    always #5 clk = ~clk;
    sa_vip_if bus(clk);
    systolic_array_top #(
        .ARRAY_ROWS(ROWS), .ARRAY_COLS(COLS), .K_DIM(REDUCTION),
        .DATA_WIDTH(DW), .WEIGHT_WIDTH(WW), .ACC_WIDTH(AW),
        .SIGNED_MATH(SIGNED_MODE), .INPUT_SKEW(SKEW)
    ) dut (
        .clk(clk), .rst_n(!bus.pins.reset), .start(bus.pins.start),
        .busy(bus.busy), .done(bus.done),
        .weight_valid(bus.pins.weight_valid), .weight_data(bus.pins.weights),
        .weight_ready(bus.weight_ready), .act_valid(bus.pins.act_valid),
        .act_data(bus.pins.activations), .act_ready(bus.act_ready),
        .result_valid(bus.result_valid), .result_data(bus.result_data),
        .result_ready(bus.pins.result_ready)
    );

    initial begin
        bus.pins.reset = 1;
        uvm_config_db#(virtual sa_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
