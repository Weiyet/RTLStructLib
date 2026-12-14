module deque #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH = 8
) (
    input  wire clk,
    input  wire rst_n,
    input  wire valid,
    output wire ready,
    input  wire push,
    input  wire back,
    input  wire [DATA_WIDTH-1:0] data_in,
    output wire [DATA_WIDTH-1:0] data_out,
    output wire empty,
    output wire full
);
    localparam PTR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1;
    localparam COUNT_WIDTH = $clog2(DEPTH+1);
    localparam integer LAST = DEPTH-1;
    reg [DATA_WIDTH-1:0] storage [0:DEPTH-1];
    reg [PTR_WIDTH-1:0] head, tail;
    reg [COUNT_WIDTH-1:0] count;

    function automatic [PTR_WIDTH-1:0] next_ptr(input [PTR_WIDTH-1:0] ptr);
        next_ptr = ptr == LAST[PTR_WIDTH-1:0] ? '0 : ptr + 1'b1;
    endfunction

    function automatic [PTR_WIDTH-1:0] prev_ptr(input [PTR_WIDTH-1:0] ptr);
        prev_ptr = ptr == 0 ? LAST[PTR_WIDTH-1:0] : ptr - 1'b1;
    endfunction

    assign empty = count == 0;
    assign full = count == DEPTH[COUNT_WIDTH-1:0];
    assign ready = rst_n && (push ? !full : !empty);
    assign data_out = empty ? 0 : storage[back ? prev_ptr(tail) : head];

    always @(posedge clk) begin
        if (!rst_n) begin
            head <= 0;
            tail <= 0;
            count <= 0;
        end else if (valid && ready) begin
            if (push) begin
                storage[back ? tail : prev_ptr(head)] <= data_in;
                count <= count + 1'b1;
            end else begin
                count <= count - 1'b1;
            end
            if (back)
                tail <= push ? next_ptr(tail) : prev_ptr(tail);
            else
                head <= push ? prev_ptr(head) : next_ptr(head);
        end
    end
endmodule
