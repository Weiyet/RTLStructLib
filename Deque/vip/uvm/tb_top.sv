module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import deque_vip_pkg::*;

    bit clk;
    always #5 clk = ~clk;
    deque_vip_if bus(clk);
    deque #(.DEPTH(`DEQUE_DEPTH), .DATA_WIDTH(`DEQUE_WIDTH)) dut (
        .clk(clk), .rst_n(bus.rst_n), .valid(bus.valid), .ready(bus.ready),
        .push(bus.push), .back(bus.back), .data_in(bus.data_in),
        .data_out(bus.data_out), .empty(bus.empty), .full(bus.full)
    );
    initial begin
        uvm_config_db#(virtual deque_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
