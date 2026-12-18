package rob_vip_params;
    localparam int DEPTH = `ROB_DEPTH;
    localparam int INDEX_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1;
    typedef bit [INDEX_WIDTH+`ROB_GEN_WIDTH-1:0] tag_t;
    typedef bit [`ROB_DATA_WIDTH-1:0] data_t;
    typedef struct packed {
        bit reset, flush, allocate, finish_valid, ready;
        tag_t ticket;
        data_t data;
    } pins_t;
endpackage

interface rob_vip_if(input bit clk);
    import rob_vip_params::*;
    pins_t pins;
    wire alloc_ready, complete_error, retire_valid;
    wire [$bits(tag_t)-1:0] alloc_tag, retire_tag;
    wire [$bits(data_t)-1:0] retire_data;
    wire [$clog2(DEPTH+1)-1:0] count;
endinterface
