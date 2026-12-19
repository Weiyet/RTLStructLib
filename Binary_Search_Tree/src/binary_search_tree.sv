module binary_search_tree #(
    parameter integer DEPTH = 8,
    parameter integer KEY_WIDTH = 16,
    parameter integer VALUE_WIDTH = 32,
    localparam PTR_WIDTH = $clog2(DEPTH+1),
    localparam ADDR_WIDTH = DEPTH > 1 ? $clog2(DEPTH) : 1
) (
    input wire clk,
    input wire rst,
    input wire req_valid,
    output wire req_ready,
    input wire [1:0] req_op,
    input wire [KEY_WIDTH-1:0] req_key,
    input wire [VALUE_WIDTH-1:0] req_value,
    output wire rsp_valid,
    input wire rsp_ready,
    output reg rsp_error,
    output reg [KEY_WIDTH-1:0] rsp_key,
    output reg [VALUE_WIDTH-1:0] rsp_value,
    output reg [PTR_WIDTH-1:0] count,
    output wire full,
    output wire empty
);
    if (DEPTH < 1 || KEY_WIDTH < 1 || VALUE_WIDTH < 1) begin : invalid_parameters
        initial $fatal(1, "Tree depth and widths must be positive");
    end

    localparam [1:0] PUT = 0, DELETE = 1, LOWER_BOUND = 3;
    localparam [1:0] IDLE = 0, WALK = 1, SUCCESSOR = 2, RESPONSE = 3;
    localparam [PTR_WIDTH-1:0] NIL = DEPTH[PTR_WIDTH-1:0];
    reg [1:0] state, op;
    reg [KEY_WIDTH-1:0] key;
    reg [VALUE_WIDTH-1:0] value;
    reg [KEY_WIDTH-1:0] keys [0:DEPTH-1];
    reg [VALUE_WIDTH-1:0] values [0:DEPTH-1];
    reg [PTR_WIDTH-1:0] left [0:DEPTH-1], right [0:DEPTH-1];
    reg [PTR_WIDTH-1:0] root, node, parent;
    reg [ADDR_WIDTH-1:0] victim;
    reg right_branch;
    reg [DEPTH-1:0] occupied;

    assign req_ready = !rst && state == IDLE;
    assign rsp_valid = !rst && state == RESPONSE;
    assign empty = count == 0;
    assign full = count == NIL;

    // Pointers include a null code. Never use it as an array address.
    wire [ADDR_WIDTH-1:0] addr = node == NIL ? '0 : node[ADDR_WIDTH-1:0];
    wire [ADDR_WIDTH-1:0] owner = parent == NIL ? '0 : parent[ADDR_WIDTH-1:0];
    wire [PTR_WIDTH-1:0] lo = left[addr];
    wire [PTR_WIDTH-1:0] hi = right[addr];
    reg [PTR_WIDTH-1:0] free_node;
    integer i;
    always @* begin
        free_node = 0;
        for (i = DEPTH-1; i >= 0; i = i-1)
            if (!occupied[i]) free_node = i[PTR_WIDTH-1:0];
    end
    wire [ADDR_WIDTH-1:0] slot = free_node[ADDR_WIDTH-1:0];

    // Insertion and removal both replace the incoming link to this node.
    wire attach = state == WALK && op == PUT && node == NIL && !full;
    wire unlink_node = (state == WALK && op == DELETE && node != NIL &&
                        key == keys[addr] && (lo == NIL || hi == NIL)) ||
                       (state == SUCCESSOR && lo == NIL);
    wire [PTR_WIDTH-1:0] replacement = attach ? free_node : (lo == NIL ? hi : lo);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            root <= NIL;
            count <= 0;
            occupied <= 0;
            rsp_error <= 0;
            rsp_key <= 0;
            rsp_value <= 0;
        end else begin
            if (attach || unlink_node) begin
                if (parent == NIL) root <= replacement;
                else if (right_branch) right[owner] <= replacement;
                else left[owner] <= replacement;
            end
            if (attach) begin
                keys[slot] <= key;
                values[slot] <= value;
                left[slot] <= NIL;
                right[slot] <= NIL;
                occupied[slot] <= 1'b1;
                count <= count + 1'b1;
            end
            if (unlink_node) begin
                occupied[addr] <= 1'b0;
                count <= count - 1'b1;
            end

            case (state)
                IDLE: if (req_valid) begin
                    op <= req_op;
                    key <= req_key;
                    value <= req_value;
                    node <= root;
                    parent <= NIL;
                    right_branch <= 0;
                    rsp_error <= 1;
                    rsp_key <= 0;
                    rsp_value <= 0;
                    state <= WALK;
                end
                WALK: begin
                    if (node == NIL) begin
                        if (attach) begin
                            rsp_error <= 0;
                            rsp_key <= key;
                            rsp_value <= value;
                        end
                        state <= RESPONSE;
                    end else if (key == keys[addr]) begin
                        rsp_error <= 0;
                        rsp_key <= key;
                        rsp_value <= op == PUT ? value : values[addr];
                        if (op == PUT) values[addr] <= value;
                        if (op == DELETE && lo != NIL && hi != NIL) begin
                            // Preserve the original response while finding the
                            // smallest entry in the right subtree.
                            victim <= addr;
                            parent <= node;
                            right_branch <= 1;
                            node <= hi;
                            state <= SUCCESSOR;
                        end else state <= RESPONSE;
                    end else begin
                        // A left turn supplies a tighter upper candidate.
                        if (op == LOWER_BOUND && key < keys[addr]) begin
                            rsp_error <= 0;
                            rsp_key <= keys[addr];
                            rsp_value <= values[addr];
                        end
                        parent <= node;
                        right_branch <= key > keys[addr];
                        node <= key > keys[addr] ? hi : lo;
                    end
                end
                SUCCESSOR: begin
                    if (lo == NIL) begin
                        keys[victim] <= keys[addr];
                        values[victim] <= values[addr];
                        state <= RESPONSE;
                    end else begin
                        parent <= node;
                        right_branch <= 0;
                        node <= lo;
                    end
                end
                RESPONSE: if (rsp_ready) state <= IDLE;
            endcase
        end
    end
endmodule
