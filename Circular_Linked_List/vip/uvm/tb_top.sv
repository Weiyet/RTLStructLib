module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import cll_vip_pkg::*;
    `include "uvm_macros.svh"

    bit clk;
    always #5 clk = ~clk;
    cll_vip_if bus(clk);
    circular_linked_list #(.MAX_NODE(`CLL_MAX_NODE), .DATA_WIDTH(`CLL_DATA_WIDTH)) dut (
        .clk(clk), .rst(bus.rst), .op(bus.op), .op_start(bus.op_start),
        .addr_in(bus.addr_in), .data_in(bus.data_in), .busy(bus.busy),
        .op_done(bus.op_done), .fault(bus.fault), .data_out(bus.data_out),
        .pre_node_addr(bus.pre_node_addr), .next_node_addr(bus.next_node_addr),
        .head(bus.head), .tail(bus.tail), .length(bus.length),
        .empty(bus.empty), .full(bus.full)
    );

    initial begin
        bus.rst = 1;
        uvm_config_db#(virtual cll_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end

    initial begin
        int timeout_cycles;
        timeout_cycles = 100000;
        void'($value$plusargs("TB_TIMEOUT_CYCLES=%d", timeout_cycles));
        repeat (timeout_cycles) @(posedge clk);
        `uvm_fatal("TIMEOUT", "Circular list test exceeded cycle limit")
    end
endmodule
