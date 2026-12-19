module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import radix_vip_pkg::*;
    bit clk;
    always #5 clk = ~clk;
    radix_vip_if bus(clk);

    radix_tree #(.DEPTH(`RADIX_DEPTH), .KEY_WIDTH(`RADIX_KEY_WIDTH),
                  .VALUE_WIDTH(`RADIX_VALUE_WIDTH)) dut (
        .clk(clk), .rst(bus.pins.reset), .req_valid(bus.pins.valid),
        .req_op(bus.pins.op), .req_key(bus.pins.key), .req_len(bus.pins.len),
        .req_value(bus.pins.value),
        .req_ready(bus.req_ready), .rsp_valid(bus.rsp_valid), .rsp_ready(bus.pins.ready),
        .rsp_error(bus.rsp_error), .rsp_key(bus.rsp_key), .rsp_len(bus.rsp_len),
        .rsp_value(bus.rsp_value),
        .count(bus.count), .full(bus.full), .empty(bus.empty)
    );

    initial begin
        bus.pins.reset = 1;
        uvm_config_db#(virtual radix_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
