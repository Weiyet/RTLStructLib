module reorder_buffer #(
    parameter integer DEPTH = 8,
    parameter integer DATA_WIDTH = 32,
    parameter integer GEN_WIDTH = 4,
    localparam INDEX_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1,
    localparam TAG_WIDTH = GEN_WIDTH + INDEX_WIDTH,
    localparam COUNT_WIDTH = $clog2(DEPTH + 1)
) (
    input wire clk,
    input wire rst,
    input wire flush,
    input wire alloc_valid,
    output wire alloc_ready,
    output wire [TAG_WIDTH-1:0] alloc_tag,
    input wire complete_valid,
    input wire [TAG_WIDTH-1:0] complete_tag,
    input wire [DATA_WIDTH-1:0] complete_data,
    output wire complete_error,
    output wire retire_valid,
    input wire retire_ready,
    output wire [TAG_WIDTH-1:0] retire_tag,
    output wire [DATA_WIDTH-1:0] retire_data,
    output reg [COUNT_WIDTH-1:0] count
);
    if (DEPTH < 1 || DATA_WIDTH < 1 || GEN_WIDTH < 1) begin : invalid_parameters
        initial $fatal(1, "ROB depth and widths must be positive");
    end

    localparam integer LAST_SLOT = DEPTH - 1;
    localparam [INDEX_WIDTH-1:0] LAST = LAST_SLOT[INDEX_WIDTH-1:0];
    localparam [COUNT_WIDTH-1:0] CAPACITY = DEPTH[COUNT_WIDTH-1:0];
    reg [INDEX_WIDTH-1:0] head, tail;
    reg [GEN_WIDTH-1:0] generation;
    reg [DEPTH-1:0] live, done;
    reg [GEN_WIDTH-1:0] epochs [0:DEPTH-1];
    reg [DATA_WIDTH-1:0] results [0:DEPTH-1];

    wire active = !rst && !flush;
    assign retire_valid = active && done[head];
    assign retire_tag = retire_valid ? {epochs[head], head} : '0;
    assign retire_data = retire_valid ? results[head] : '0;
    wire retire = retire_valid && retire_ready;

    // Retirement can release the slot at tail even when the ring is full.
    assign alloc_ready = active && (count != CAPACITY || retire);
    assign alloc_tag = alloc_ready ? {generation, tail} : '0;
    wire allocate = alloc_valid && alloc_ready;

    // Completions always refer to ownership before the edge.
    wire [INDEX_WIDTH-1:0] slot = complete_tag[INDEX_WIDTH-1:0];
    wire [GEN_WIDTH-1:0] epoch = complete_tag[TAG_WIDTH-1:INDEX_WIDTH];
    wire in_range = {1'b0, slot} < DEPTH[INDEX_WIDTH:0];
    wire accepted = in_range && live[slot] && !done[slot] && epochs[slot] == epoch;
    assign complete_error = active && complete_valid && !accepted;

    always @(posedge clk) begin
        if (rst || flush) begin
            count <= 0;
            live <= 0;
            done <= 0;
            // Flush preserves the next ticket. Reset restarts the tag stream.
            head <= rst ? '0 : tail;
            if (rst) begin
                tail <= 0;
                generation <= 0;
            end
        end else begin
            if (allocate && !retire) count <= count + 1'b1;
            if (retire && !allocate) count <= count - 1'b1;
            if (complete_valid && accepted) begin
                results[slot] <= complete_data;
                done[slot] <= 1'b1;
            end
            if (retire) begin
                live[head] <= 1'b0;
                done[head] <= 1'b0;
                head <= head == LAST ? '0 : head + 1'b1;
            end
            if (allocate) begin
                live[tail] <= 1'b1;
                epochs[tail] <= generation;
                if (tail == LAST) begin
                    tail <= 0;
                    generation <= generation + 1'b1;
                end else begin
                    tail <= tail + 1'b1;
                end
            end
        end
    end
endmodule
