package sa_vip_params;
    localparam int ROWS = `SA_ARRAY_ROWS, COLS = `SA_ARRAY_COLS, REDUCTION = `SA_K_DIM;
    localparam int DW = `SA_DATA_WIDTH, WW = `SA_WEIGHT_WIDTH, AW = `SA_ACC_WIDTH;
    localparam bit SIGNED_MODE = `SA_SIGNED_MATH, SKEW = `SA_INPUT_SKEW;
    localparam int ACT_BEATS = REDUCTION + (SKEW ? 0 : ROWS-1);
    localparam int LATENCY = ((REDUCTION + ROWS-1) / ROWS) * (3*ROWS + COLS);
    typedef bit [COLS*WW-1:0] weights_t;
    typedef bit [ROWS*DW-1:0] activations_t;
    typedef struct packed {
        bit reset, start, weight_valid, act_valid, result_ready;
        weights_t weights;
        activations_t activations;
    } pins_t;
endpackage

interface sa_vip_if(input bit clk);
    import sa_vip_params::*;
    pins_t pins;
    wire busy, done, weight_ready, act_ready, result_valid;
    wire [COLS*AW-1:0] result_data;
endinterface
