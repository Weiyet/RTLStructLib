`timescale 1ns/1ps
module tb #(parameter DEPTH = 8, DATA_WIDTH = 8);
    bit clk, rst_n, valid, push, back;
    logic [DATA_WIDTH-1:0] data_in;
    wire [DATA_WIDTH-1:0] data_out;
    wire ready, empty, full;
    logic [DATA_WIDTH-1:0] model[$], removed;
    integer seed, discarded;
    always #5 clk = !clk;
`ifdef DEQUE_NETLIST
    deque dut (.*);
`else
    deque #(.DEPTH(DEPTH), .DATA_WIDTH(DATA_WIDTH)) dut (.*);
`endif
    task automatic step(input bit insert_op, select_back, enable, reset_n);
        bit expected_ready;
        logic [DATA_WIDTH-1:0] expected_data;
        @(negedge clk);
        rst_n = reset_n;
        push = insert_op;
        back = select_back;
        valid = enable;
        data_in = '0;
        for (int offset = 0; offset < DATA_WIDTH; offset += 32)
            data_in |= DATA_WIDTH'($urandom) << offset;
        #1;
        expected_ready = rst_n && (push ? model.size() < DEPTH : model.size() > 0);
        expected_data = 0;
        if (model.size())
            expected_data = back ? model[model.size()-1] : model[0];
        if (ready !== expected_ready || empty !== (model.size() == 0) ||
            full !== (model.size() == DEPTH) || data_out !== expected_data)
            $fatal(1, "Deque mismatch at %0t size=%0d push=%b back=%b", $time, model.size(), push, back);
        @(posedge clk);
        if (!rst_n) model.delete();
        else if (valid && expected_ready) begin
            if (push && back) model.push_back(data_in);
            else if (push) model.push_front(data_in);
            else if (back) removed = model.pop_back();
            else removed = model.pop_front();
        end
    endtask
    initial begin
        if (!$value$plusargs("SEED=%d", seed)) seed = 123;
        discarded = $urandom(seed);
        for (int side = 0; side < 2; side++) begin
            repeat (DEPTH+1) step(1, side, 1, 1);
            step(0, side, 0, 1);
            step(0, !side, 0, 1);
            repeat (2*DEPTH+1) begin
                step(0, !side, 1, 1);
                step(1, side, 1, 1);
            end
            repeat (DEPTH+1) step(0, !side, 1, 1);
        end
        repeat (500) step($urandom, $urandom, $urandom, 1);
        repeat (DEPTH) step(1, 1, 1, 1);
        step(1, 0, 1, 0);
        step(0, 0, 1, 1);
        $display("Deque PASS");
        $finish;
    end
endmodule
