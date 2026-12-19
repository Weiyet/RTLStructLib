`timescale 1ns/1ps
`ifndef TREE_DUT
`define TREE_DUT binary_search_tree
`endif
module tb #(parameter DEPTH = 8, KEY_WIDTH = 16, VALUE_WIDTH = 32,
            parameter CYCLES_PER_NODE = 1);
    localparam MAX_CYCLES = CYCLES_PER_NODE * DEPTH + 1;
    typedef bit [KEY_WIDTH-1:0] key_t;
    typedef bit [VALUE_WIDTH-1:0] value_t;
    bit clk, rst, req_valid, rsp_ready;
    bit [1:0] req_op;
    key_t req_key;
    value_t req_value;
    wire req_ready, rsp_valid, rsp_error, full, empty;
    wire [KEY_WIDTH-1:0] rsp_key;
    wire [VALUE_WIDTH-1:0] rsp_value;
    wire [$clog2(DEPTH+1)-1:0] count;
    key_t keys[0:DEPTH-1];
    value_t values[0:DEPTH-1];
    int used, checked, seed, discarded;

    always #5 clk = !clk;
`ifdef BST_NETLIST
    `TREE_DUT dut (.*);
`else
    `TREE_DUT #(.DEPTH(DEPTH), .KEY_WIDTH(KEY_WIDTH), .VALUE_WIDTH(VALUE_WIDTH)) dut (.*);
`endif

    task automatic reset_tree;
        @(negedge clk);
        rst = 1;
        req_valid = 1;
        rsp_ready = 1;
        @(posedge clk);
        #1;
        used = 0;
        if (req_ready || rsp_valid || count !== 0 || !empty || full)
            $fatal(1, "Reset failed");
        rst = 0;
        req_valid = 0;
        rsp_ready = 0;
    endtask

    task automatic command(input bit [1:0] op, input key_t key, input value_t value = 0);
        int found, age, stalls;
        bit error;
        key_t expected_key;
        value_t expected_value;
        @(negedge clk);
        if (req_ready !== 1 || rsp_valid !== 0) $fatal(1, "Not idle");
        req_valid = 1;
        req_op = op;
        req_key = key;
        req_value = value;
        rsp_ready = 0;
        @(posedge clk);
        #1;
        // Poison the inputs after acceptance to catch uncaptured requests.
        req_valid = 0;
        req_op = ~op;
        req_key = ~key;
        req_value = ~value;

        // Unordered reference table with a linear lower-bound search.
        found = -1;
        expected_key = 0;
        expected_value = 0;
        for (int i = 0; i < used; i++) begin
            if (keys[i] == key || (op == 3 && keys[i] > key &&
                                   (found < 0 || keys[i] < expected_key))) begin
                found = i;
                expected_key = keys[i];
                expected_value = values[i];
            end
        end
        if (op == 0 && (found >= 0 || used < DEPTH)) begin
            if (found < 0) begin
                found = used;
                used++;
            end
            keys[found] = key;
            values[found] = value;
            expected_key = key;
            expected_value = value;
        end
        if (op == 1 && found >= 0) begin
            used--;
            keys[found] = keys[used];
            values[found] = values[used];
        end
        error = found < 0;
        age = 0;
        while (rsp_valid !== 1) begin
            if (req_ready !== 0 || age >= MAX_CYCLES) $fatal(1, "Traversal timeout or early ready");
            @(posedge clk);
            #1;
            age++;
        end
        stalls = $urandom_range(3);
        for (int delay = 0; delay <= stalls; delay++) begin
            if (rsp_valid !== 1 || req_ready !== 0 || rsp_error !== error ||
                rsp_key !== expected_key || rsp_value !== expected_value ||
                count !== used || full !== (used == DEPTH) || empty !== (used == 0))
                $fatal(1, "command=%d op=%d key=%h expected=%b/%h/%h got=%b/%h/%h count=%d/%d",
                       checked, op, key, error, expected_key, expected_value,
                       rsp_error, rsp_key, rsp_value, count, used);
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
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        reset_tree();
        command(3, 0);
        command(0, 4, '1);
        command(0, 2, 2);
        command(0, 8, 8);
        command(0, 6, 6);
        command(0, 7, 7);
        command(1, 4);
        command(3, 5);
        command(2, 7);
        command(1, 6);
        command(2, 8);
        reset_tree();
        for (int i = 0; i < DEPTH; i++) command(0, key_t'(i), value_t'(i));
        command(0, '1);
        command(0, 0, '1);
        command(2, 0);
        command(1, 0);
        command(0, '1, '1);
        command(3, '1);
        reset_tree();
        repeat (600) begin
            key = 0;
            value = 0;
            for (int i = 0; i < KEY_WIDTH; i += 32)
                key |= key_t'($urandom) << i;
            for (int i = 0; i < VALUE_WIDTH; i += 32)
                value |= value_t'($urandom) << i;
            if (used && $urandom_range(2) == 0) key = keys[$urandom_range(used-1)];
            else if ($urandom_range(1)) key = key_t'($urandom_range(2*DEPTH));
            command($urandom, key, value);
        end
        while (used > 0) begin
            command(3, 0);
            command(1, keys[0]);
        end
        command(2, 0);
        $display("ALL TESTS PASSED: %0d commands", checked);
        $finish;
    end
endmodule
