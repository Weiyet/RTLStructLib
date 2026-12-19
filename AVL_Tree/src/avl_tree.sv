module avl_tree #(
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
    localparam [3:0] IDLE = 0, WALK = 1, SUCCESSOR = 2, BALANCE = 3,
                     CHECK_CHILD = 4, ROTATE = 5, FIX_LOWER = 6, FIX_UPPER = 7,
                     RESPONSE = 8;
    localparam [PTR_WIDTH-1:0] NIL = DEPTH[PTR_WIDTH-1:0];
    // Preserve binary encoding. Yosys 0.9 one-hot recoding can leave the
    // response bit unknown after synchronous reset in SKY130 simulation.
    (* fsm_encoding = "none" *) reg [3:0] state;
    reg [1:0] op;
    reg [KEY_WIDTH-1:0] key;
    reg [VALUE_WIDTH-1:0] value;
    reg [KEY_WIDTH-1:0] keys [0:DEPTH-1];
    reg [VALUE_WIDTH-1:0] values [0:DEPTH-1];
    reg [PTR_WIDTH-1:0] left [0:DEPTH-1], right [0:DEPTH-1];
    reg [PTR_WIDTH-1:0] height [0:DEPTH-1];
    reg [DEPTH-1:0] occupied;
    reg [PTR_WIDTH-1:0] root, node;
    reg [ADDR_WIDTH-1:0] victim;

    // Each stack entry identifies an ancestor and its outgoing search link.
    reg [PTR_WIDTH-1:0] path [0:DEPTH-1];
    reg [DEPTH-1:0] went_right;
    reg [PTR_WIDTH-1:0] level;
    wire [PTR_WIDTH-1:0] previous = level == 0 ? '0 : level - 1'b1;
    wire [ADDR_WIDTH-1:0] top = previous[ADDR_WIDTH-1:0];
    wire [ADDR_WIDTH-1:0] push_at = level[ADDR_WIDTH-1:0];

    assign req_ready = !rst && state == IDLE;
    assign rsp_valid = !rst && state == RESPONSE;
    assign empty = count == 0;
    assign full = count == NIL;

    function automatic [ADDR_WIDTH-1:0] address(input [PTR_WIDTH-1:0] ptr);
        address = ptr == NIL ? '0 : ptr[ADDR_WIDTH-1:0];
    endfunction

    reg [PTR_WIDTH-1:0] free_node;
    integer i;
    always @* begin
        free_node = 0;
        for (i = DEPTH-1; i >= 0; i = i-1)
            if (!occupied[i]) free_node = i[PTR_WIDTH-1:0];
    end

    // Share the child and height reads across traversal and both rotations.
    reg [PTR_WIDTH-1:0] child, promoted;
    reg heavy_right, inner;
    wire [PTR_WIDTH-1:0] pivot = inner ? child : node;
    wire [PTR_WIDTH-1:0] focus = state == CHECK_CHILD ? child :
                                 state == FIX_UPPER ? promoted :
                                 (state == ROTATE || state == FIX_LOWER) ? pivot : node;
    wire [ADDR_WIDTH-1:0] addr = address(focus);
    wire [ADDR_WIDTH-1:0] slot = address(free_node);
    wire [ADDR_WIDTH-1:0] owner = address(path[top]);
    wire [PTR_WIDTH-1:0] lo = left[addr];
    wire [PTR_WIDTH-1:0] hi = right[addr];
    wire [PTR_WIDTH-1:0] lh = lo == NIL ? '0 : height[address(lo)];
    wire [PTR_WIDTH-1:0] rh = hi == NIL ? '0 : height[address(hi)];
    wire [PTR_WIDTH-1:0] new_height = (lh > rh ? lh : rh) + 1'b1;
    wire balanced = {1'b0, lh} <= {1'b0, rh} + 1'b1 &&
                    {1'b0, rh} <= {1'b0, lh} + 1'b1;

    wire equal_key = key == keys[addr];
    wire two_children = lo != NIL && hi != NIL;
    wire descend = (state == WALK && node != NIL &&
                    (!equal_key || (op == DELETE && two_children))) ||
                   (state == SUCCESSOR && lo != NIL);
    wire go_right = state == WALK && key >= keys[addr];
    wire attach = state == WALK && op == PUT && node == NIL && !full;
    wire remove_node = (state == WALK && op == DELETE && node != NIL &&
                        equal_key && !two_children) || (state == SUCCESSOR && lo == NIL);

    // An inner rotation acts on the heavy child in the opposite direction.
    wire rotate_left = heavy_right ^ inner;
    wire [PTR_WIDTH-1:0] rising = rotate_left ? hi : lo;
    wire [ADDR_WIDTH-1:0] rising_addr = address(rising);
    wire [PTR_WIDTH-1:0] replacement = state == ROTATE ? rising :
                                       attach ? free_node : (lo == NIL ? hi : lo);
    wire ascend = attach || remove_node || (state == BALANCE && balanced) ||
                  (state == FIX_UPPER && !inner);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            root <= NIL;
            count <= 0;
            occupied <= 0;
            level <= 0;
            rsp_error <= 0;
            rsp_key <= 0;
            rsp_value <= 0;
        end else begin
            if (descend) begin
                path[push_at] <= node;
                went_right[push_at] <= go_right;
                level <= level + 1'b1;
                node <= go_right ? hi : lo;
            end

            if (attach || remove_node || (state == ROTATE && !inner)) begin
                if (level == 0) root <= replacement;
                else if (went_right[top]) right[owner] <= replacement;
                else left[owner] <= replacement;
            end
            if (attach) begin
                keys[slot] <= key;
                values[slot] <= value;
                left[slot] <= NIL;
                right[slot] <= NIL;
                height[slot] <= 1;
                occupied[slot] <= 1'b1;
                count <= count + 1'b1;
            end
            if (remove_node) begin
                occupied[addr] <= 1'b0;
                count <= count - 1'b1;
            end

            case (state)
                IDLE: if (req_valid) begin
                    op <= req_op;
                    key <= req_key;
                    value <= req_value;
                    node <= root;
                    level <= 0;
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
                        end else state <= RESPONSE;
                    end else if (equal_key) begin
                        rsp_error <= 0;
                        rsp_key <= key;
                        rsp_value <= op == PUT ? value : values[addr];
                        if (op == PUT) values[addr] <= value;
                        if (op == DELETE) begin
                            if (two_children) begin
                                victim <= addr;
                                state <= SUCCESSOR;
                            end
                        end else state <= RESPONSE;
                    end else if (op == LOWER_BOUND && key < keys[addr]) begin
                        rsp_error <= 0;
                        rsp_key <= keys[addr];
                        rsp_value <= values[addr];
                    end
                end
                SUCCESSOR: if (lo == NIL) begin
                    keys[victim] <= keys[addr];
                    values[victim] <= values[addr];
                end
                BALANCE: begin
                    if (balanced) height[addr] <= new_height;
                    else begin
                        heavy_right <= rh > lh;
                        child <= rh > lh ? hi : lo;
                        state <= CHECK_CHILD;
                    end
                end
                CHECK_CHILD: begin
                    // A tie after deletion needs only the outer rotation.
                    inner <= heavy_right ? lh > rh : rh > lh;
                    state <= ROTATE;
                end
                ROTATE: begin
                    promoted <= rising;
                    if (rotate_left) begin
                        right[addr] <= left[rising_addr];
                        left[rising_addr] <= pivot;
                    end else begin
                        left[addr] <= right[rising_addr];
                        right[rising_addr] <= pivot;
                    end
                    if (inner) begin
                        if (heavy_right) right[address(node)] <= rising;
                        else left[address(node)] <= rising;
                    end
                    state <= FIX_LOWER;
                end
                FIX_LOWER: begin
                    height[addr] <= new_height;
                    state <= FIX_UPPER;
                end
                FIX_UPPER: begin
                    height[addr] <= new_height;
                    if (inner) begin
                        inner <= 0;
                        state <= ROTATE;
                    end
                end
                RESPONSE: if (rsp_ready) state <= IDLE;
                default: state <= IDLE;
            endcase

            // Deletion can unbalance several ancestors. Always unwind to root.
            if (ascend) begin
                if (level == 0) state <= RESPONSE;
                else begin
                    level <= previous;
                    node <= path[top];
                    state <= BALANCE;
                end
            end
        end
    end
endmodule
