package tcam_vip_params;
    localparam int DEPTH = `TCAM_DEPTH;
    localparam int ADDR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1;
    typedef bit [ADDR_WIDTH-1:0] addr_t;
    typedef bit [`TCAM_KEY_WIDTH-1:0] key_t;
    typedef bit [`TCAM_DATA_WIDTH-1:0] data_t;
    typedef struct packed {
        bit reset, write_en, invalidate, search_en;
        addr_t addr;
        key_t key, mask, query;
        data_t data;
    } pins_t;
endpackage

interface tcam_vip_if(input bit clk);
    import tcam_vip_params::*;
    pins_t pins;
    wire update_error, result_valid, match, multi_match;
    wire [DEPTH-1:0] match_vec;
    wire [ADDR_WIDTH-1:0] match_addr;
    wire [`TCAM_DATA_WIDTH-1:0] match_data;
endinterface
