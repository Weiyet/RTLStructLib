`timescale 1ns/1ps
module tb #(parameter KEY_WIDTH = 32, INDEX_WIDTH = 6);
    localparam BANK_SIZE = 1 << INDEX_WIDTH;
    typedef bit [KEY_WIDTH-1:0] key_t;
    bit clk, rst, clear, insert_en, query_en;
    key_t insert_key, query_key;
    wire result_valid, possibly_present;
    bit [BANK_SIZE-1:0] seen_a, seen_b;
    int cycles, seed, discarded;

    always #5 clk = !clk;
`ifdef BLOOM_NETLIST
    bloom_filter dut (.*);
`else
    bloom_filter #(.KEY_WIDTH(KEY_WIDTH), .INDEX_WIDTH(INDEX_WIDTH)) dut (.*);
`endif

    // Reference polynomial long division, including the leading x^32 term.
    function automatic bit [31:0] remainder(input key_t key);
        bit [KEY_WIDTH+31:0] dividend;
        dividend = {key, 32'b0};
        for (int i = KEY_WIDTH-1; i >= 0; i--)
            if (dividend[i+32])
                dividend[i +: 33] = dividend[i +: 33] ^ 33'h104c11db7;
        remainder = dividend[31:0];
    endfunction

    task automatic step(input bit insert_req, input key_t key,
                        input bit query_req, input key_t query,
                        input bit clear_req = 0, reset_req = 0);
        bit valid, expected;
        bit [31:0] hash;
        @(negedge clk);
        rst = reset_req;
        clear = clear_req;
        insert_en = insert_req;
        insert_key = key;
        query_en = query_req;
        query_key = query;
        valid = query_req && !clear_req && !reset_req;
        hash = remainder(query);
        expected = valid && seen_a[hash[0 +: INDEX_WIDTH]] && seen_b[hash[16 +: INDEX_WIDTH]];
        if (clear_req || reset_req) begin
            seen_a = 0;
            seen_b = 0;
        end else if (insert_req) begin
            hash = remainder(key);
            seen_a[hash[0 +: INDEX_WIDTH]] = 1;
            seen_b[hash[16 +: INDEX_WIDTH]] = 1;
        end
        @(posedge clk);
        #1;
        if (result_valid !== valid || possibly_present !== expected)
            $fatal(1, "cycle=%d query=%h expected=%b/%b got=%b/%b",
                   cycles, query, valid, expected, result_valid, possibly_present);
        cycles++;
    endtask

    initial begin
        key_t key, query, last_key;
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        if (remainder(key_t'(1)) !== 32'h04c11db7)
            $fatal(1, "CRC reference failed known vector");
        step(1, 0, 1, 0, 0, 1);
        step(1, 0, 1, 0);
        step(1, 0, 1, 0);
        step(1, 0, 1, 0, 1);
        // At INDEX_WIDTH=6, 65 sets A[0] and 70 sets B[0].
        step(1, key_t'(65), 1, 0);
        step(1, key_t'(70), 1, 0);
        step(0, 0, 1, 0);
        step(0, 0, 0, 0);
        for (int i = 0; i < KEY_WIDTH; i++) begin
            key = key_t'(1) << i;
            step(0, 0, 0, 0, 1);
            step(1, key, 1, key);
            step(0, 0, 1, 0);
            step(0, 0, 1, key);
        end
        step(1, '1, 1, '1, 0, 1);
        step(0, 0, 1, '1);
        last_key = 0;
        repeat (1000) begin
            key = 0;
            query = 0;
            for (int i = 0; i < KEY_WIDTH; i += 32) begin
                key |= key_t'($urandom) << i;
                query |= key_t'($urandom) << i;
            end
            if ($urandom_range(3) == 0) query = last_key;
            step($urandom, key, $urandom_range(4) != 0, query, $urandom_range(63) == 0);
            if (insert_en && !clear) last_key = key;
        end
        $display("ALL TESTS PASSED: %0d cycles", cycles);
        $finish;
    end
endmodule
