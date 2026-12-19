package bst_vip_params;
    localparam int DEPTH = `BST_DEPTH;
    typedef bit [`BST_KEY_WIDTH-1:0] key_t;
    typedef bit [`BST_VALUE_WIDTH-1:0] value_t;
    typedef struct packed {
        bit reset, valid, ready;
        bit [1:0] op;
        key_t key;
        value_t value;
    } pins_t;
endpackage

interface bst_vip_if(input bit clk);
    import bst_vip_params::*;
    pins_t pins;
    int max_cycles = DEPTH + 1;
    wire req_ready, rsp_valid, rsp_error, full, empty;
    wire [$bits(key_t)-1:0] rsp_key;
    wire [$bits(value_t)-1:0] rsp_value;
    wire [$clog2(DEPTH+1)-1:0] count;
endinterface
