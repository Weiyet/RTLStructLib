`timescale 1ns/1ps
module tb #(parameter DEPTH = 8, KEY_WIDTH = 32, VALUE_WIDTH = 16);
    typedef bit [KEY_WIDTH-1:0] key_t;
    typedef bit [VALUE_WIDTH-1:0] value_t;
    typedef bit [$clog2(KEY_WIDTH+1)-1:0] len_t;
    bit clk, rst, req_valid, rsp_ready;
    bit [1:0] req_op;
    key_t req_key;
    value_t req_value;
    len_t req_len;
    wire req_ready, rsp_valid, rsp_error, empty, full;
    wire [KEY_WIDTH-1:0] rsp_key;
    wire [VALUE_WIDTH-1:0] rsp_value;
    wire [$clog2(KEY_WIDTH+1)-1:0] rsp_len;
    wire [$clog2(DEPTH+1)-1:0] count;
    key_t keys[0:DEPTH-1];
    value_t values[0:DEPTH-1];
    int lengths[0:DEPTH-1];
    int used, checked, seed, discarded;

    always #5 clk = !clk;
`ifdef RADIX_NETLIST
    radix_tree dut (.*);
`else
    radix_tree #(.DEPTH(DEPTH), .KEY_WIDTH(KEY_WIDTH), .VALUE_WIDTH(VALUE_WIDTH)) dut (.*);
`endif

    task automatic reset_tree;
        @(negedge clk);
        rst = 1;
        req_valid = 1;
        rsp_ready = 1;
        @(posedge clk);
        #1;
        used = 0;
        if (req_ready !== 0 || rsp_valid !== 0 || count !== 0 || empty !== 1 || full !== 0)
            $fatal(1, "Reset failed");
        rst = 0;
        req_valid = 0;
        rsp_ready = 0;
    endtask

    task automatic command(input bit [1:0] op, input key_t key, input len_t len,
                           input value_t value = 0);
        int found, age, stalls, best;
        bit error;
        key_t expected_key, base;
        value_t expected_value;
        len_t expected_len;
        @(negedge clk);
        if (req_ready !== 1 || rsp_valid !== 0) $fatal(1, "Not idle");
        req_valid = 1;
        req_op = op;
        req_key = key;
        req_len = len;
        req_value = value;
        rsp_ready = 0;
        @(posedge clk);
        #1;
        req_valid = 0;
        req_key = ~key;
        req_value = ~value;
        req_len = ~len;
        req_op = ~op;

        // Flat reference table. Compare significant bits only, regardless of host bits.
        found = -1;
        best = -1;
        for (int i = 0; i < used; i++) begin
            if ((op == 3 || lengths[i] == len) && lengths[i] > best &&
                (key >> (KEY_WIDTH-lengths[i])) == (keys[i] >> (KEY_WIDTH-lengths[i]))) begin
                found = i;
                best = lengths[i];
            end
        end
        if (op == 0 && len <= KEY_WIDTH && (found >= 0 || used < DEPTH)) begin
            if (found < 0) begin
                found = used;
                used++;
            end
            base = key;
            for (int i = 0; i < KEY_WIDTH-len; i++) base[i] = 0;
            keys[found] = base;
            lengths[found] = len;
            values[found] = value;
        end
        error = found < 0;
        expected_key = error ? 0 : keys[found];
        expected_len = error ? 0 : lengths[found];
        expected_value = error ? 0 : values[found];
        if (op == 1 && !error) begin
            used--;
            keys[found] = keys[used];
            lengths[found] = lengths[used];
            values[found] = values[used];
        end

        age = 0;
        while (rsp_valid !== 1) begin
            if (req_ready !== 0 || age >= DEPTH+1) $fatal(1, "Timeout or early ready");
            @(posedge clk);
            #1;
            age++;
        end
        stalls = $urandom_range(3);
        for (int delay = 0; delay <= stalls; delay++) begin
            if (rsp_valid !== 1 || req_ready !== 0 || rsp_error !== error ||
                rsp_key !== expected_key || rsp_len !== expected_len || rsp_value !== expected_value ||
                count !== used || full !== (used == DEPTH) || empty !== (used == 0))
                $fatal(1, "cmd=%0d op=%d %h/%0d expected=%b %h/%0d %h got=%b %h/%0d %h count=%d/%d",
                       checked, op, key, len, error, expected_key, expected_len, expected_value,
                       rsp_error, rsp_key, rsp_len, rsp_value, count, used);
            rsp_ready = delay == stalls;
            @(posedge clk);
            #1;
        end
        rsp_ready = 0;
        checked++;
    endtask

    initial begin
        key_t key;
        value_t value;
        len_t len;
        int entry;
        string dump;
        if ($value$plusargs("VCDFILE=%s", dump)) begin
            $dumpfile(dump);
            $dumpvars(0, tb);
        end
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        reset_tree();
        command(3, '1, 0);
        command(0, '1, KEY_WIDTH, '1);
        command(0, 0, KEY_WIDTH, 2);
        command(0, '1, 0, 3);
        command(2, 0, 0);
        command(0, '1, 1, 4);
        command(3, '1, '1);
        command(1, '1, KEY_WIDTH);
        command(3, '1, KEY_WIDTH);
        command(1, 0, 0);
        command(3, 0, 0);
        command(1, 0, KEY_WIDTH);
        command(3, '1, 0);
        command(0, 0, '1);
        command(1, 0, '1);
        reset_tree();
        // Distinct full-width keys use every fork and leaf when the key space permits.
        for (int i = 0; i < DEPTH; i++) command(0, key_t'(i), KEY_WIDTH, value_t'(i));
        command(0, 0, 0, '1);
        command(0, 0, KEY_WIDTH, '1);
        for (int i = 0; i < DEPTH; i++) command(3, key_t'(i), 0);
        for (int i = 0; i < DEPTH; i++) command(1, key_t'(i), KEY_WIDTH);
        repeat (600) begin
            key = 0;
            value = 0;
            for (int j = 0; j < KEY_WIDTH; j += 32) key |= key_t'($urandom) << j;
            for (int j = 0; j < VALUE_WIDTH; j += 32) value |= value_t'($urandom) << j;
            len = $urandom_range(KEY_WIDTH+1);
            if (used && $urandom_range(2) == 0) begin
                entry = $urandom_range(used-1);
                len = lengths[entry];
                key = keys[entry] | (key >> len);
            end
            command($urandom, key, len, value);
        end
        while (used > 0) command(1, keys[0], lengths[0]);
        command(3, 0, 0);
        $display("ALL TESTS PASSED: %0d commands", checked);
        $finish;
    end
endmodule
