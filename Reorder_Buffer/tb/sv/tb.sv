`timescale 1ns/1ps
module tb #(parameter DEPTH = 8, DATA_WIDTH = 32, GEN_WIDTH = 4);
    localparam IW = DEPTH > 1 ? $clog2(DEPTH) : 1;
    typedef bit [IW+GEN_WIDTH-1:0] tag_t;
    typedef bit [DATA_WIDTH-1:0] data_t;
    bit clk, rst, flush, alloc_valid, complete_valid, retire_ready;
    tag_t complete_tag;
    data_t complete_data;
    wire alloc_ready, retire_valid, complete_error;
    wire [IW+GEN_WIDTH-1:0] alloc_tag, retire_tag;
    wire [DATA_WIDTH-1:0] retire_data;
    wire [$clog2(DEPTH+1)-1:0] count;

    always #5 clk = !clk;
`ifdef ROB_NETLIST
    reorder_buffer dut (.*);
`else
    reorder_buffer #(.DEPTH(DEPTH), .DATA_WIDTH(DATA_WIDTH), .GEN_WIDTH(GEN_WIDTH)) dut (.*);
`endif

    // Ordered list independent of the DUT's circular storage.
    tag_t tickets [0:DEPTH-1];
    data_t values [0:DEPTH-1];
    bit finished [0:DEPTH-1];
    int used, issued, cycles, retired, seed, discarded;

    task automatic step(input bit allocate, finish_valid, input tag_t ticket,
                        input data_t value, input bit ready,
                        input bit cancel = 0, reset = 0);
        bit active, valid, pop, can_alloc;
        tag_t next_tag;
        int target;
        @(negedge clk);
        rst = reset;
        flush = cancel;
        alloc_valid = allocate;
        complete_valid = finish_valid;
        complete_tag = ticket;
        complete_data = value;
        retire_ready = ready;
        active = !cancel && !reset;
        valid = active && used > 0 && finished[0];
        pop = valid && ready;
        can_alloc = active && (used < DEPTH || pop);
        next_tag = (tag_t'(issued / DEPTH) << IW) | tag_t'(issued % DEPTH);
        target = -1;
        for (int i = 0; i < used; i++)
            if (tickets[i] == ticket && !finished[i]) target = i;
        #2;
        if (alloc_ready !== can_alloc || alloc_tag !== (can_alloc ? next_tag : '0) ||
            retire_valid !== valid || retire_tag !== (valid ? tickets[0] : '0) ||
            retire_data !== (valid ? values[0] : '0) ||
            complete_error !== (active && finish_valid && target < 0))
            $fatal(1, "cycle=%0d used=%0d tag=%h alloc=%b/%h retire=%b/%h/%h error=%b",
                   cycles, used, ticket, alloc_ready, alloc_tag, retire_valid,
                   retire_tag, retire_data, complete_error);
        if (!active) begin
            used = 0;
            if (reset) issued = 0;
        end else begin
            if (finish_valid && target >= 0) begin
                values[target] = value;
                finished[target] = 1;
            end
            if (pop) begin
                used--;
                retired++;
                for (int i = 0; i < used; i++) begin
                    tickets[i] = tickets[i+1];
                    values[i] = values[i+1];
                    finished[i] = finished[i+1];
                end
            end
            if (can_alloc && allocate) begin
                tickets[used] = next_tag;
                finished[used] = 0;
                used++;
                issued++;
            end
        end
        @(posedge clk);
        #1;
        if (int'(count) !== used) $fatal(1, "cycle=%0d count=%0d expected=%0d", cycles, count, used);
        cycles++;
    endtask

    initial begin
        data_t data;
        tag_t ticket;
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        step(1, 1, 0, '1, 1, 0, 1);
        step(1, 1, 0, '1, 1);
        repeat (DEPTH) step(1, 0, 0, 0, 0);
        step(0, 1, '1, 0, 1);
        for (int i = DEPTH-1; i >= 0; i--)
            step(0, 1, tickets[i], ~data_t'(i), 1);
        step(1, 1, 0, 0, 0);
        step(1, 1, 0, 0, 1);
        step(0, 1, 0, 0, 1);
        step(1, 1, tickets[0], '1, 1, 1);
        repeat (DEPTH) step(1, 0, 0, 0, 0);
        ticket = tickets[0];
        step(0, 0, 0, 0, 0, 1);
        step(1, 0, 0, 0, 0);
        step(0, 1, ticket, '1, 0);
        step(0, 1, tickets[0], 0, 0);
        step(1, 1, tickets[0], '1, 1, 0, 1);
        repeat (2000) begin
            data = 0;
            for (int i = 0; i < DATA_WIDTH; i += 32)
                data |= data_t'($urandom) << i;
            ticket = tag_t'($urandom);
            if (used && $urandom_range(4))
                ticket = tickets[$urandom_range(used-1)];
            step($urandom, $urandom_range(3) != 0, ticket, data, $urandom,
                 $urandom_range(100) == 0);
        end
        repeat (2*DEPTH+1) step(0, used != 0, tickets[0], '1, 1);
        if (used || !retired) $fatal(1, "Drain failed or no retirements");
        $display("ALL TESTS PASSED: %0d cycles, %0d retirements", cycles, retired);
        $finish;
    end
endmodule
