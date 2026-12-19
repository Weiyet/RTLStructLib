package bloom_vip_params;
    localparam int KEY_WIDTH = `BLOOM_KEY_WIDTH;
    localparam int INDEX_WIDTH = `BLOOM_INDEX_WIDTH;
    typedef bit [KEY_WIDTH-1:0] key_t;
    typedef struct packed {
        bit reset, clear, insert_en, query_en;
        key_t key, query;
    } pins_t;
endpackage

interface bloom_vip_if(input bit clk);
    import bloom_vip_params::*;
    pins_t pins;
    wire result_valid, possibly_present;
endinterface
