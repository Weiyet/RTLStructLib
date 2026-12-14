module digital_cam #(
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
        initial $fatal(1, "CAM depth and widths must be positive");
    end

    reg [DEPTH-1:0] valid;
    reg [KEY_WIDTH-1:0] keys [0:DEPTH-1];
    reg [DATA_WIDTH-1:0] payloads [0:DEPTH-1];
    localparam [ADDR_WIDTH:0] LIMIT = DEPTH[ADDR_WIDTH:0];
    wire in_range = {1'b0, write_addr} < LIMIT;
    wire [DEPTH-1:0] hits;

    genvar slot;
    generate
        for (slot = 0; slot < DEPTH; slot = slot + 1) begin : compare
            assign hits[slot] = valid[slot] && keys[slot] == search_key;
        end
    endgenerate

    reg [ADDR_WIDTH-1:0] winner;
    integer index;
    always @* begin
        winner = 0;
        for (index = DEPTH-1; index >= 0; index = index - 1)
            if (hits[index]) winner = index[ADDR_WIDTH-1:0];
    end

    always @(posedge clk) begin
        if (!rst && write_en && !invalidate && in_range) begin
            keys[write_addr] <= write_key;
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
            match <= search_en && |hits;
            multi_match <= search_en && |(hits & (hits - 1'b1));
            match_vec <= search_en ? hits : '0;
            match_addr <= search_en ? winner : '0;
            match_data <= search_en && |hits ? payloads[winner] : '0;
        end
    end
endmodule
