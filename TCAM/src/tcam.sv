module tcam #(
    parameter integer DEPTH = 16,
    parameter integer KEY_WIDTH = 32,
    parameter integer DATA_WIDTH = 64,
    localparam ADDR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1
) (
    input wire clk,
    input wire rst,
    input wire write_en,
    input wire invalidate,
    input wire [ADDR_WIDTH-1:0] write_addr,
    input wire [KEY_WIDTH-1:0] write_key,
    input wire [KEY_WIDTH-1:0] write_mask, // 1 ignores the corresponding key bit
    input wire [DATA_WIDTH-1:0] write_data,
    output reg update_error,
    input wire search_en,
    input wire [KEY_WIDTH-1:0] search_key,
    output reg result_valid,
    output reg match,
    output reg multi_match,
    output reg [DEPTH-1:0] match_vec,
    output reg [ADDR_WIDTH-1:0] match_addr,
    output reg [DATA_WIDTH-1:0] match_data
);
    if (DEPTH < 1 || KEY_WIDTH < 1 || DATA_WIDTH < 1) begin : invalid_parameters
        initial $fatal(1, "TCAM depth and widths must be positive");
    end

    reg [DEPTH-1:0] valid;
    reg [KEY_WIDTH-1:0] keys [0:DEPTH-1];
    reg [KEY_WIDTH-1:0] masks [0:DEPTH-1];
    reg [DATA_WIDTH-1:0] payloads [0:DEPTH-1];
    localparam [ADDR_WIDTH:0] LIMIT = DEPTH[ADDR_WIDTH:0];
    wire in_range = {1'b0, write_addr} < LIMIT;
    wire [DEPTH-1:0] hits;

    // Node 1 covers all slots. Each left child covers the lower addresses.
    // Pad unused leaves with misses so every level has complete pairs.
    localparam LEAVES = 1 << $clog2(DEPTH);
    genvar node;
    generate
        for (node = 2*LEAVES-1; node >= 1; node = node - 1) begin : tree
            wire found, multiple;
            wire [ADDR_WIDTH-1:0] winner;
            wire [DATA_WIDTH-1:0] value;
            if (node < LEAVES) begin : pair
                localparam LEFT = 2 * node;
                localparam RIGHT = LEFT + 1;
                assign found = tree[LEFT].found || tree[RIGHT].found;
                assign multiple = tree[LEFT].multiple || tree[RIGHT].multiple ||
                                  (tree[LEFT].found && tree[RIGHT].found);
                assign winner = tree[LEFT].found ? tree[LEFT].winner : tree[RIGHT].winner;
                assign value = tree[LEFT].found ? tree[LEFT].value : tree[RIGHT].value;
            end else if (node < LEAVES + DEPTH) begin : entry
                localparam SLOT = node - LEAVES;
                wire [KEY_WIDTH-1:0] mismatch = (keys[SLOT] ^ search_key) & ~masks[SLOT];
                assign hits[SLOT] = valid[SLOT] && !(|mismatch);
                assign found = hits[SLOT];
                assign multiple = 1'b0;
                assign winner = SLOT[ADDR_WIDTH-1:0];
                assign value = payloads[SLOT];
            end else begin : padding
                assign found = 1'b0;
                assign multiple = 1'b0;
                assign winner = '0;
                assign value = '0;
            end
        end
    endgenerate

    // Only valid bits expose stored words, so reset need not gate these writes.
    always @(posedge clk) begin
        if (write_en && !invalidate && in_range) begin
            keys[write_addr] <= write_key;
            masks[write_addr] <= write_mask;
            payloads[write_addr] <= write_data;
        end
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            valid <= 0;
            update_error <= 0;
            result_valid <= 0;
            match <= 0;
            multi_match <= 0;
            match_vec <= 0;
            match_addr <= 0;
            match_data <= 0;
        end else begin
            if ((write_en || invalidate) && in_range)
                valid[write_addr] <= !invalidate;
            update_error <= (write_en || invalidate) && !in_range;
            result_valid <= search_en;
            match <= search_en && tree[1].found;
            multi_match <= search_en && tree[1].multiple;
            match_vec <= search_en ? hits : '0;
            match_addr <= search_en && tree[1].found ? tree[1].winner : '0;
            match_data <= search_en && tree[1].found ? tree[1].value : '0;
        end
    end
endmodule
