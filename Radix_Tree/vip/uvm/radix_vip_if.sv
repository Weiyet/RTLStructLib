package radix_vip_params;
    localparam int DEPTH = `RADIX_DEPTH;
    typedef bit [`RADIX_KEY_WIDTH-1:0] key_t;
    typedef bit [`RADIX_VALUE_WIDTH-1:0] value_t;
    typedef bit [$clog2(`RADIX_KEY_WIDTH+1)-1:0] len_t;
    typedef struct packed {
        bit reset, valid, ready;
        bit [1:0] op;
        key_t key;
        len_t len;
        value_t value;
    } pins_t;
endpackage

interface radix_vip_if(input bit clk);
    import radix_vip_params::*;
    pins_t pins;
    int max_cycles = DEPTH + 1;
    wire req_ready, rsp_valid, rsp_error, full, empty;
    wire [$bits(key_t)-1:0] rsp_key;
    wire [$bits(len_t)-1:0] rsp_len;
    wire [$bits(value_t)-1:0] rsp_value;
    wire [$clog2(DEPTH+1)-1:0] count;
endinterface
