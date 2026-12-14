module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import cam_vip_pkg::*;
    bit clk;
    always #5 clk = ~clk;
    cam_vip_if bus(clk);

    digital_cam #(.DEPTH(`CAM_DEPTH), .KEY_WIDTH(`CAM_KEY_WIDTH),
                  .DATA_WIDTH(`CAM_DATA_WIDTH)) dut (
        .clk(clk), .rst(bus.pins.reset), .write_en(bus.pins.write_en),
        .invalidate(bus.pins.invalidate), .write_addr(bus.pins.addr),
        .write_key(bus.pins.key), .write_data(bus.pins.data),
        .search_en(bus.pins.search_en), .search_key(bus.pins.query),
        .update_error(bus.update_error), .result_valid(bus.result_valid),
        .match(bus.match), .multi_match(bus.multi_match),
        .match_vec(bus.match_vec), .match_addr(bus.match_addr), .match_data(bus.match_data)
    );

    initial begin
        bus.pins.reset = 1;
        uvm_config_db#(virtual cam_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
