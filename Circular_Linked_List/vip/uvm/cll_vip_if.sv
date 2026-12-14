package cll_vip_params;
    localparam int CAPACITY = `CLL_MAX_NODE;
    typedef bit [$clog2(CAPACITY+1)-1:0] addr_t;
    typedef bit [`CLL_DATA_WIDTH-1:0] data_t;
    localparam addr_t NIL = addr_t'(CAPACITY);
    localparam bit [2:0] READ_ADDR = 0, INSERT_ADDR = 1, DELETE_VALUE = 2,
                         DELETE_ADDR = 3, INSERT_INDEX = 5, DELETE_INDEX = 7;
endpackage

interface cll_vip_if(input bit clk);
    import cll_vip_params::*;
    bit rst, op_start;
    bit [2:0] op;
    addr_t addr_in;
    data_t data_in;
    wire busy, op_done, fault, full, empty;
    wire [$bits(addr_t)-1:0] length, head, tail, pre_node_addr, next_node_addr;
    wire [$bits(data_t)-1:0] data_out;

    task automatic issue(input bit [2:0] command, input addr_t address,
                         input data_t value, input bit abort_request = 0);
        @(negedge clk);
        rst = 0;
        op = command;
        addr_in = address;
        data_in = value;
        op_start = 1;
        @(negedge clk);
        rst = abort_request;
        op = INSERT_INDEX;
        addr_in = 0;
        data_in = ~value;
        if (!abort_request) begin
            while (!op_done && !rst) @(negedge clk);
        end
        @(negedge clk);
        op_start = 0;
        rst = 0;
    endtask
endinterface
