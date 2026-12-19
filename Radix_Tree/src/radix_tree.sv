module radix_tree #(
    parameter integer DEPTH = 8,
    parameter integer KEY_WIDTH = 32,
    parameter integer VALUE_WIDTH = 16,
    localparam LEN_WIDTH = $clog2(KEY_WIDTH+1),
    localparam COUNT_WIDTH = $clog2(DEPTH+1)
) (
    input wire clk,
    input wire rst,
    input wire req_valid,
    output wire req_ready,
    input wire [1:0] req_op,
    input wire [KEY_WIDTH-1:0] req_key,
    input wire [LEN_WIDTH-1:0] req_len,
    input wire [VALUE_WIDTH-1:0] req_value,
    output wire rsp_valid,
    input wire rsp_ready,
    output reg rsp_error,
    output reg [KEY_WIDTH-1:0] rsp_key,
    output reg [LEN_WIDTH-1:0] rsp_len,
    output reg [VALUE_WIDTH-1:0] rsp_value,
    output reg [COUNT_WIDTH-1:0] count,
    output wire full,
    output wire empty
);
    if (DEPTH < 1 || KEY_WIDTH < 1 || VALUE_WIDTH < 1) begin : invalid_parameters
        initial $fatal(1, "Tree depth and widths must be positive");
    end

    // Each fork without a route has exactly two children.
    localparam NODES = 2*DEPTH-1;
    localparam PTR_WIDTH = $clog2(NODES+1);
    localparam ADDR_WIDTH = NODES > 1 ? $clog2(NODES) : 1;
    localparam [PTR_WIDTH-1:0] NIL = NODES[PTR_WIDTH-1:0];
    localparam [1:0] PUT = 0, DELETE = 1, LPM = 3;
    localparam [1:0] IDLE = 0, WALK = 1, SPLIT = 2, RESPONSE = 3;

    (* fsm_encoding = "none" *) reg [1:0] state;
    reg [1:0] op;
    reg [KEY_WIDTH-1:0] key;
    reg [LEN_WIDTH-1:0] length;
    reg [VALUE_WIDTH-1:0] value;
    reg [KEY_WIDTH-1:0] keys [0:NODES-1];
    reg [LEN_WIDTH-1:0] lengths [0:NODES-1];
    reg [VALUE_WIDTH-1:0] values [0:NODES-1];
    reg [PTR_WIDTH-1:0] left [0:NODES-1], right [0:NODES-1];
    reg [NODES-1:0] occupied, present;
    reg [PTR_WIDTH-1:0] root, node, parent, grandparent, sibling, leaf;
    reg parent_has_route, direction, parent_direction;

    assign req_ready = !rst && state == IDLE;
    assign rsp_valid = !rst && state == RESPONSE;
    assign full = count == DEPTH[COUNT_WIDTH-1:0];
    assign empty = count == 0;

    function automatic [KEY_WIDTH-1:0] mask(input [LEN_WIDTH-1:0] len);
        mask = {KEY_WIDTH{1'b1}} << (KEY_WIDTH[LEN_WIDTH-1:0] - len);
    endfunction

    // Bits are numbered from the MSB. A full-width key has no next branch.
    function automatic branch(input [KEY_WIDTH-1:0] word, input [LEN_WIDTH-1:0] len);
        branch = |(word & ({1'b1, {(KEY_WIDTH-1){1'b0}}} >> len));
    endfunction

    reg [PTR_WIDTH-1:0] free_node;
    integer i;
    always @* begin
        free_node = 0;
        for (i = NODES-1; i >= 0; i = i-1)
            if (!occupied[i]) free_node = i[PTR_WIDTH-1:0];
    end

    wire [ADDR_WIDTH-1:0] addr = node == NIL ? '0 : node[ADDR_WIDTH-1:0];
    wire [ADDR_WIDTH-1:0] slot = free_node[ADDR_WIDTH-1:0];
    wire [LEN_WIDTH-1:0] len = lengths[addr];
    wire [PTR_WIDTH-1:0] lo = left[addr], hi = right[addr];
    wire [KEY_WIDTH-1:0] difference = key ^ keys[addr];
    wire follows = node != NIL && length >= len && (difference & mask(len)) == 0;
    wire descend = follows && length > len;
    wire turn = branch(key, len);

    // A new route either covers the old subtree or diverges inside its edge.
    wire covers = node != NIL && length < len && (difference & mask(length)) == 0;
    wire diverges = node != NIL && !covers && !follows;
    reg [LEN_WIDTH-1:0] common;
    integer j;
    always @* begin
        common = 0;
        for (j = 0; j < KEY_WIDTH; j = j+1)
            if (difference[j]) common = KEY_WIDTH[LEN_WIDTH-1:0] - 1'b1 - j[LEN_WIDTH-1:0];
    end
    wire splitting = state == SPLIT;
    wire [LEN_WIDTH-1:0] new_len = splitting ? common : length;
    wire old_right = branch(keys[addr], new_len);
    wire [PTR_WIDTH-1:0] other = splitting ? leaf : NIL;
    wire [PTR_WIDTH-1:0] old_subtree = splitting || covers ? node : NIL;

    wire valid_len;
    if (KEY_WIDTH == (1 << LEN_WIDTH)-1) begin : all_lengths_valid
        assign valid_len = 1;
    end else begin : check_length
        assign valid_len = length <= KEY_WIDTH[LEN_WIDTH-1:0];
    end
    wire insert = state == WALK && op == PUT && !full && valid_len && !follows;
    wire erase = state == WALK && op == DELETE && follows && length == len && present[addr];
    wire bypass = erase && (lo == NIL || hi == NIL);
    // Removing a leaf below a route-less fork also removes that fork.
    wire collapse = bypass && lo == NIL && hi == NIL && parent != NIL && !parent_has_route;
    wire [PTR_WIDTH-1:0] owner = collapse ? grandparent : parent;
    wire [ADDR_WIDTH-1:0] owner_addr = owner[ADDR_WIDTH-1:0];
    wire owner_right = collapse ? parent_direction : direction;
    wire [PTR_WIDTH-1:0] replacement = collapse ? sibling :
                                       bypass ? (lo == NIL ? hi : lo) : free_node;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            root <= NIL;
            occupied <= 0;
            count <= 0;
            rsp_error <= 0;
            rsp_key <= 0;
            rsp_len <= 0;
            rsp_value <= 0;
        end else begin
            if (insert || splitting) begin
                occupied[slot] <= 1;
                present[slot] <= !splitting;
                keys[slot] <= key & mask(new_len);
                lengths[slot] <= new_len;
                values[slot] <= value;
                left[slot] <= old_right ? other : old_subtree;
                right[slot] <= old_right ? old_subtree : other;
            end
            if (splitting || (insert && !diverges) || bypass) begin
                if (owner == NIL) root <= replacement;
                else if (owner_right) right[owner_addr] <= replacement;
                else left[owner_addr] <= replacement;
            end

            case (state)
                IDLE: if (req_valid) begin
                    op <= req_op;
                    key <= req_key;
                    length <= req_op == LPM ? KEY_WIDTH[LEN_WIDTH-1:0] : req_len;
                    value <= req_value;
                    node <= root;
                    parent <= NIL;
                    rsp_error <= 1;
                    rsp_key <= 0;
                    rsp_len <= 0;
                    rsp_value <= 0;
                    state <= WALK;
                end
                WALK: begin
                    state <= RESPONSE;
                    if (valid_len) begin
                        // Keep the last matching route while walking toward a longer one.
                        if (follows && present[addr] && (!descend || op == LPM)) begin
                            rsp_error <= 0;
                            rsp_key <= keys[addr];
                            rsp_len <= len;
                            rsp_value <= values[addr];
                        end
                        if (descend) begin
                            grandparent <= parent;
                            parent_direction <= direction;
                            parent <= node;
                            direction <= turn;
                            sibling <= turn ? lo : hi;
                            parent_has_route <= present[addr];
                            node <= turn ? hi : lo;
                            state <= WALK;
                        end else if (op == PUT && (!full || (follows && present[addr]))) begin
                            rsp_error <= 0;
                            rsp_key <= key & mask(length);
                            rsp_len <= length;
                            rsp_value <= value;
                            if (follows) begin
                                present[addr] <= 1;
                                values[addr] <= value;
                                if (!present[addr]) count <= count + 1'b1;
                            end else if (diverges) begin
                                // Reserve the new leaf, then allocate its shared fork.
                                leaf <= free_node;
                                state <= SPLIT;
                            end else count <= count + 1'b1;
                        end else if (erase) begin
                            count <= count - 1'b1;
                            present[addr] <= 0;
                            if (bypass) occupied[addr] <= 0;
                            if (collapse) occupied[parent[ADDR_WIDTH-1:0]] <= 0;
                        end
                    end
                end
                SPLIT: begin
                    count <= count + 1'b1;
                    state <= RESPONSE;
                end
                RESPONSE: if (rsp_ready) state <= IDLE;
            endcase
        end
    end
endmodule
