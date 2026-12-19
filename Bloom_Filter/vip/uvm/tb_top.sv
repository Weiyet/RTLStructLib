module tb_top;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import bloom_vip_pkg::*;
    bit clk;
    always #5 clk = ~clk;
    bloom_vip_if bus(clk);

    bloom_filter #(.KEY_WIDTH(`BLOOM_KEY_WIDTH), .INDEX_WIDTH(`BLOOM_INDEX_WIDTH)) dut (
        .clk(clk), .rst(bus.pins.reset), .clear(bus.pins.clear),
        .insert_en(bus.pins.insert_en), .insert_key(bus.pins.key),
        .query_en(bus.pins.query_en), .query_key(bus.pins.query),
        .result_valid(bus.result_valid), .possibly_present(bus.possibly_present)
    );

    initial begin
        bus.pins.reset = 1;
        uvm_config_db#(virtual bloom_vip_if)::set(null, "uvm_test_top*", "vif", bus);
        run_test();
    end
endmodule
