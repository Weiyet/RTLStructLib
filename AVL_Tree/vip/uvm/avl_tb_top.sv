module avl_tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import bst_vip_pkg::*;
    bit clk;
    always #5 clk = ~clk;
    bst_vip_if bus(clk);

    avl_tree #(.DEPTH(`BST_DEPTH), .KEY_WIDTH(`BST_KEY_WIDTH),
               .VALUE_WIDTH(`BST_VALUE_WIDTH)) dut (
        .clk(clk), .rst(bus.pins.reset), .req_valid(bus.pins.valid),
        .req_op(bus.pins.op), .req_key(bus.pins.key), .req_value(bus.pins.value),
        .req_ready(bus.req_ready), .rsp_valid(bus.rsp_valid), .rsp_ready(bus.pins.ready),
        .rsp_error(bus.rsp_error), .rsp_key(bus.rsp_key), .rsp_value(bus.rsp_value),
        .count(bus.count), .full(bus.full), .empty(bus.empty)
    );

    initial begin
        bus.max_cycles = 9 * `BST_DEPTH + 1;
        bus.pins.reset = 1;
        uvm_config_db#(virtual bst_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
