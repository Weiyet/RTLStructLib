module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import rob_vip_pkg::*;
    bit clk;
    always #5 clk = ~clk;
    rob_vip_if bus(clk);

    reorder_buffer #(.DEPTH(`ROB_DEPTH), .DATA_WIDTH(`ROB_DATA_WIDTH),
                     .GEN_WIDTH(`ROB_GEN_WIDTH)) dut (
        .clk(clk), .rst(bus.pins.reset), .flush(bus.pins.flush),
        .alloc_valid(bus.pins.allocate), .alloc_ready(bus.alloc_ready),
        .alloc_tag(bus.alloc_tag), .complete_valid(bus.pins.finish_valid),
        .complete_tag(bus.pins.ticket), .complete_data(bus.pins.data),
        .complete_error(bus.complete_error), .retire_valid(bus.retire_valid),
        .retire_ready(bus.pins.ready), .retire_tag(bus.retire_tag),
        .retire_data(bus.retire_data), .count(bus.count)
    );

    initial begin
        bus.pins.reset = 1;
        uvm_config_db#(virtual rob_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
