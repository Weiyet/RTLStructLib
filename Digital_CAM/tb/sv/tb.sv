`timescale 1ns/1ps
module tb #(parameter DEPTH = 16, KEY_WIDTH = 32, DATA_WIDTH = 64);
    localparam ADDR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1;
    typedef bit [KEY_WIDTH-1:0] key_t;
    typedef bit [DATA_WIDTH-1:0] data_t;
    typedef bit [ADDR_WIDTH-1:0] addr_t;
    bit clk, rst, write_en, invalidate, search_en;
    addr_t write_addr;
    key_t write_key, search_key;
    data_t write_data;
    wire update_error, result_valid, match, multi_match;
    wire [DEPTH-1:0] match_vec;
    wire [ADDR_WIDTH-1:0] match_addr;
    wire [DATA_WIDTH-1:0] match_data;
    bit [DEPTH-1:0] occupied;
    key_t keys [0:DEPTH-1];
    data_t payloads [0:DEPTH-1];
    integer seed, discarded, checked;

    always #5 clk = !clk;
`ifdef DIGITAL_CAM_NETLIST
    digital_cam dut (.*);
`else
    digital_cam #(.DEPTH(DEPTH), .KEY_WIDTH(KEY_WIDTH), .DATA_WIDTH(DATA_WIDTH)) dut (.*);
`endif

    task automatic step(input bit write_req, clear_req, input addr_t addr,
                        input key_t key, input data_t data, input bit lookup,
                        input key_t query, input bit reset_req = 0);
        bit [DEPTH-1:0] expected;
        addr_t first;
        data_t value;
        bit error;
        integer count;
        @(negedge clk);
        rst = reset_req;
        write_en = write_req;
        invalidate = clear_req;
        write_addr = addr;
        write_key = key;
        write_data = data;
        search_en = lookup;
        search_key = query;
        expected = 0;
        first = 0;
        value = 0;
        count = 0;
        if (rst) occupied = 0;
        for (int slot = 0; slot < DEPTH; slot++) begin
            if (lookup && occupied[slot] && keys[slot] == query) begin
                if (count == 0) begin
                    first = addr_t'(slot);
                    value = payloads[slot];
                end
                expected[slot] = 1;
                count++;
            end
        end
        error = !rst && (write_req || clear_req) && addr >= DEPTH;
        if (!rst && !error && (write_req || clear_req)) begin
            occupied[addr] = !clear_req;
            keys[addr] = key;
            payloads[addr] = data;
        end
        @(posedge clk);
        #1;
        if (update_error !== error || result_valid !== (lookup && !rst) ||
            match !== (count > 0) || multi_match !== (count > 1) ||
            match_vec !== expected || match_addr !== first || match_data !== value)
            $fatal(1, "cycle=%0d query=%h hits=%h/%h addr=%d/%d data=%h/%h",
                   checked, query, match_vec, expected, match_addr, first, match_data, value);
        checked++;
    endtask

    initial begin
        key_t key, query;
        data_t data;
        int slot;
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        checked = 0;
        step(1, 0, 0, 0, 0, 1, 0, 1);
        for (int addr = DEPTH-1; addr >= 0; addr--)
            step(1, 0, addr_t'(addr), 0, data_t'(addr+1), 1, 0);
        step(1, 1, 0, '1, '1, 1, 0);
        step(0, 0, 0, 0, 0, 1, 0);
        step(1, 0, 0, '1, '1, 0, 0);
        step(1, 0, 0, 0, 0, 1, '1);
        step(1, 0, '1, '1, '1, 1, 0);
        step(0, 1, '1, 0, 0, 1, '1);
        // Exercise every hit pattern, including duplicates across subtrees.
        if (DEPTH <= 8) begin
            for (int mask = 0; mask < (1 << DEPTH); mask++) begin
                for (int addr = 0; addr < DEPTH; addr++)
                    step(1, 0, addr_t'(addr), key_t'(mask[addr]), data_t'(addr), 0, 0);
                step(0, 0, 0, 0, 0, 1, key_t'(1));
            end
        end
        repeat (1000) begin
            key = 0;
            data = 0;
            for (int offset = 0; offset < KEY_WIDTH; offset += 32)
                key |= key_t'($urandom) << offset;
            for (int offset = 0; offset < DATA_WIDTH; offset += 32)
                data |= data_t'($urandom) << offset;
            slot = $urandom_range(DEPTH-1, 0);
            query = occupied[slot] && $urandom_range(1, 0) ? keys[slot] : key;
            step($urandom, $urandom_range(4, 0) == 0, addr_t'($urandom),
                 key, data, $urandom_range(4, 0) != 0, query);
        end
        step(1, 0, 0, 0, 0, 1, 0, 1);
        step(0, 0, 0, 0, 0, 1, 0);
        $display("ALL TESTS PASSED: %0d cycles", checked);
        $finish;
    end
endmodule
