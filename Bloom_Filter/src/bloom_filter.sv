module bloom_filter #(
    parameter integer KEY_WIDTH = 32,
    parameter integer INDEX_WIDTH = 6
) (
    input wire clk,
    input wire rst,
    input wire clear,
    input wire insert_en,
    input wire [KEY_WIDTH-1:0] insert_key,
    input wire query_en,
    input wire [KEY_WIDTH-1:0] query_key,
    output reg result_valid,
    output reg possibly_present
);
    if (KEY_WIDTH < 1 || INDEX_WIDTH < 1 || INDEX_WIDTH > 16) begin : invalid_parameters
        initial $fatal(1, "Expected KEY_WIDTH >= 1 and INDEX_WIDTH in 1..16");
    end

    localparam BANK_SIZE = 1 << INDEX_WIDTH;
    reg [BANK_SIZE-1:0] bank_a, bank_b;

    // MSB-first CRC, zero seed and no final inversion. Take one index
    // from each half so that insert and query need no variable division.
    function automatic [2*INDEX_WIDTH-1:0] indices(input [KEY_WIDTH-1:0] key);
        reg [31:0] crc;
        integer i;
        begin
            crc = 0;
            for (i = KEY_WIDTH-1; i >= 0; i = i-1)
                crc = (crc << 1) ^ ({32{crc[31] ^ key[i]}} & 32'h04c11db7);
            indices = {crc[16 +: INDEX_WIDTH], crc[0 +: INDEX_WIDTH]};
        end
    endfunction

    wire [INDEX_WIDTH-1:0] insert_a, insert_b, query_a, query_b;
    assign {insert_b, insert_a} = indices(insert_key);
    assign {query_b, query_a} = indices(query_key);

    always @(posedge clk) begin
        if (rst || clear) begin
            bank_a <= '0;
            bank_b <= '0;
            result_valid <= 1'b0;
            possibly_present <= 1'b0;
        end else begin
            if (insert_en) begin
                bank_a[insert_a] <= 1'b1;
                bank_b[insert_b] <= 1'b1;
            end
            result_valid <= query_en;
            possibly_present <= query_en && bank_a[query_a] && bank_b[query_b];
        end
    end
endmodule
