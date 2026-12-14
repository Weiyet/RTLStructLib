interface deque_vip_if(input bit clk);
    bit rst_n, valid, push, back;
    bit [`DEQUE_WIDTH-1:0] data_in;
    wire ready, empty, full;
    wire [`DEQUE_WIDTH-1:0] data_out;
endinterface
